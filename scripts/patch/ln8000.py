#!/usr/bin/env python3
"""Port the LionSemi LN8000 charge pump driver into the sweet kernel tree.

sweet boards ship with either a TI BQ2597x or a LionSemi LN8000 charge
pump; the device tree defines both (ln8000 at I2C 0x51, bq2597x at
0x66). The PixelOS upstream only carries the BQ2597x driver, so LN8000
units get no charge pump power supply and USBPD fast charging loops
with "cp_psy not found".

Driver files in patches/ln8000/ are vendored from the LineageOS
sm6150 kernel (MasMasBertelur/los_kernel_xiaomi_sm6150, stable
8ad4a0a), which enables CONFIG_CHARGER_LN8000 for sweet. The
pd_policy_manager hunks below mirror that tree's LN8000 handling,
with a NULL guard the original lacks in usbpd_check_ln8000_chg().
"""
import os
import shutil
import sys

TI_DIR = os.path.join("drivers", "power", "supply", "ti")


def log(msg):
    print(f"[*] {msg}")


def fail(msg):
    print(f"[!] {msg}")
    sys.exit(1)


def replace_exact(path, old, new, label):
    with open(path) as f:
        text = f.read()
    if new in text:
        log(f"{label}: already applied")
        return
    if old not in text:
        fail(f"{label}: anchor not found in {path}; upstream changed, "
             "refusing to guess")
    with open(path, "w") as f:
        f.write(text.replace(old, new, 1))
    log(f"{label}: applied")


def main():
    kernel_dir = os.getcwd()
    wrapper_dir = os.path.dirname(os.path.dirname(
        os.path.dirname(os.path.abspath(__file__))))
    vendor_dir = os.path.join(wrapper_dir, "patches", "ln8000")
    ti_dir = os.path.join(kernel_dir, TI_DIR)
    if not os.path.isdir(ti_dir):
        fail(f"{ti_dir} not found; run this from the kernel tree root")

    for name in ("ln8000_charger.c", "ln8000_charger.h"):
        src = os.path.join(vendor_dir, name)
        dst = os.path.join(ti_dir, name)
        if not os.path.isfile(src):
            fail(f"vendored driver file missing: {src}")
        shutil.copyfile(src, dst)
        log(f"installed {TI_DIR}/{name}")

    replace_exact(
        os.path.join(ti_dir, "Kconfig"),
        'config K6_CHARGE\n',
        'config CHARGER_LN8000\n'
        '\ttristate "LionSemi LN8000 Battery Charger"\n'
        '\tdepends on I2C\n'
        '\tselect REGMAP_I2C\n'
        '\thelp\n'
        '\t  Say Y to enable support for the LN8000 charger\n'
        '\n'
        'config K6_CHARGE\n',
        "Kconfig CHARGER_LN8000",
    )

    replace_exact(
        os.path.join(ti_dir, "Makefile"),
        'obj-$(CONFIG_BQ2597X_CHARGE_PUMP)\t+= bq2597x_charger.o pd_policy_manager.o cp_qc30.o\n',
        'obj-$(CONFIG_BQ2597X_CHARGE_PUMP)\t+= bq2597x_charger.o pd_policy_manager.o cp_qc30.o\n'
        'obj-$(CONFIG_CHARGER_LN8000)    += ln8000_charger.o pd_policy_manager.o cp_qc30.o\n',
        "Makefile ln8000_charger.o",
    )

    pd = os.path.join(ti_dir, "pd_policy_manager.c")

    replace_exact(
        pd,
        '#define PM_WORK_RUN_INTERVAL\t\t100\n',
        '//config monitor time (ms)\n'
        '#define PM_WORK_RUN_NORMAL_INTERVAL\t\t500\n'
        '#define PM_WORK_RUN_CRITICAL_INTERVAL\t\t100\n',
        "pd_policy_manager monitor intervals",
    )

    replace_exact(
        pd,
        'static void usbpd_check_cp_psy(struct usbpd_pm *pdpm)\n',
        '/* get capacity from battery power supply property */\n'
        'static int pd_get_batt_capacity(struct usbpd_pm *pdpm, int *capacity)\n'
        '{\n'
        '\tunion power_supply_propval pval = {0,};\n'
        '\tint rc = 0;\n'
        '\n'
        '\tusbpd_check_batt_psy(pdpm);\n'
        '\n'
        '\tif (!pdpm->sw_psy)\n'
        '\t\treturn -ENODEV;\n'
        '\n'
        '\trc = power_supply_get_property(pdpm->sw_psy,\n'
        '\t\t\t\tPOWER_SUPPLY_PROP_CAPACITY, &pval);\n'
        '\tif (rc < 0) {\n'
        '\t\tpr_info("Couldn\'t get battery capacity:%d\\n", rc);\n'
        '\t\treturn rc;\n'
        '\t}\n'
        '\n'
        '\tpr_info("battery capacity is : %d\\n", pval.intval);\n'
        '\n'
        '\t*capacity = pval.intval;\n'
        '\treturn rc;\n'
        '}\n'
        '\n'
        'static void usbpd_check_cp_psy(struct usbpd_pm *pdpm)\n',
        "pd_policy_manager pd_get_batt_capacity",
    )

    replace_exact(
        pd,
        '\t\tif (!pdpm->cp_psy)\n'
        '\t\t\tpr_err("cp_psy not found\\n");\n'
        '\t}\n'
        '}\n'
        '\n'
        'static void usbpd_check_cp_sec_psy(struct usbpd_pm *pdpm)\n',
        '\t\tif (!pdpm->cp_psy) {\n'
        '\t\t\tpdpm->cp_psy = power_supply_get_by_name("ln8000");\n'
        '\t\t\tif (!pdpm->cp_psy)\n'
        '\t\t\t\tpr_err("cp_psy not found\\n");\n'
        '\t\t}\n'
        '\t}\n'
        '}\n'
        '\n'
        'static bool ln8000_is_valid = false;\n'
        'static bool usbpd_check_ln8000_chg(struct usbpd_pm *pdpm)\n'
        '{\n'
        '\tint rc;\n'
        '\tunion power_supply_propval val;\n'
        '\n'
        '\tif (!pdpm->cp_psy) {\n'
        '\t\tln8000_is_valid = false;\n'
        '\t\treturn false;\n'
        '\t}\n'
        '\n'
        '\trc = power_supply_get_property(pdpm->cp_psy,\n'
        '\t\t\t\tPOWER_SUPPLY_PROP_MODEL_NAME, &val);\n'
        '\tif (rc < 0) {\n'
        '\t\tpr_err("Failed getting charger IC name, rc=%d\\n", rc);\n'
        '\t\tln8000_is_valid = false;\n'
        '\t\treturn false;\n'
        '\t}\n'
        '\n'
        '\tif (strcmp(val.strval, "ln8000") == 0) {\n'
        '\t\tln8000_is_valid = true;\n'
        '\t\tpr_err("Getting ln8000 charger IC name, rc=%d\\n", rc);\n'
        '\t} else {\n'
        '\t\tln8000_is_valid = false;\n'
        '\t\tpr_err("Failed getting ln8000 charger IC name, rc=%d\\n", rc);\n'
        '\t}\n'
        '\treturn ln8000_is_valid;\n'
        '}\n'
        '\n'
        'static void usbpd_check_cp_sec_psy(struct usbpd_pm *pdpm)\n',
        "pd_policy_manager ln8000 psy fallback and detection",
    )

    replace_exact(
        pd,
        '#define TAPER_TIMEOUT\t(5000 / PM_WORK_RUN_INTERVAL)\n'
        '#define IBUS_CHANGE_TIMEOUT  (500 / PM_WORK_RUN_INTERVAL)\n'
        'static int usbpd_pm_fc2_charge_algo(struct usbpd_pm *pdpm)\n'
        '{\n'
        '\tint ret = 0;\n'
        '\tint steps;\n',
        'static int usbpd_pm_fc2_charge_algo(struct usbpd_pm *pdpm)\n'
        '{\n'
        '\tint ret = 0;\n'
        '\tint steps;\n'
        '\tint taper_timeout;\n'
        '\tint ibus_change_timeout;\n'
        '\n'
        '\tif (ln8000_is_valid) {\n'
        '\t\ttaper_timeout = 5000 / PM_WORK_RUN_NORMAL_INTERVAL;\n'
        '\t\tibus_change_timeout = 500 / PM_WORK_RUN_NORMAL_INTERVAL;\n'
        '\t} else {\n'
        '\t\ttaper_timeout = 5000 / PM_WORK_RUN_CRITICAL_INTERVAL;\n'
        '\t\tibus_change_timeout = 500 / PM_WORK_RUN_CRITICAL_INTERVAL;\n'
        '\t}\n',
        "pd_policy_manager fc2 timeouts",
    )

    for old, new, label in (
        ('ibus_lmt_change_timer++ > IBUS_CHANGE_TIMEOUT',
         'ibus_lmt_change_timer++ > ibus_change_timeout',
         "pd_policy_manager ibus timeout use"),
        ('cool_overcharge_timer++ > TAPER_TIMEOUT',
         'cool_overcharge_timer++ > taper_timeout',
         "pd_policy_manager cool overcharge timeout use"),
        ('fc2_taper_timer++ > TAPER_TIMEOUT',
         'fc2_taper_timer++ > taper_timeout',
         "pd_policy_manager fc2 taper timeout use"),
    ):
        replace_exact(pd, old, new, label)

    replace_exact(
        pd,
        '\tint effective_fcc_val = 0;\n'
        '\tint thermal_level = 0;\n'
        '\tstatic int curr_fcc_lmt, curr_ibus_lmt, retry_count;\n',
        '\tint effective_fcc_val = 0;\n'
        '\tint thermal_level = 0;\n'
        '\tint capacity = 0;\n'
        '\tstatic int curr_fcc_lmt, curr_ibus_lmt, retry_count;\n',
        "pd_policy_manager capacity variable",
    )

    replace_exact(
        pd,
        '\t\tusbpd_pm_check_slowly_charging_enabled(pdpm);\n',
        '\t\tusbpd_pm_check_slowly_charging_enabled(pdpm);\n'
        '\t\tpd_get_batt_capacity(pdpm, &capacity);\n',
        "pd_policy_manager capacity read",
    )

    replace_exact(
        pd,
        '\t\t} else if (pdpm->cp.vbat_volt > pm_config.bat_volt_lp_lmt - 50) {\n'
        '\t\t\tpr_info("batt_volt %d is too high for cp, charging with switch charger\\n",\n',
        '\t\t} else if (pdpm->cp.vbat_volt > pm_config.bat_volt_lp_lmt - 50 || capacity > 90) {\n'
        '\t\t\tpr_info("batt_volt %d or capacity is too high for cp, charging with switch charger\\n",\n',
        "pd_policy_manager capacity charge pump cutoff",
    )

    replace_exact(
        pd,
        'static void usbpd_pm_workfunc(struct work_struct *work)\n'
        '{\n'
        '\tstruct usbpd_pm *pdpm = container_of(work, struct usbpd_pm,\n'
        '\t\t\t\t\tpm_work.work);\n'
        '\n',
        'static void usbpd_pm_workfunc(struct work_struct *work)\n'
        '{\n'
        '\tstruct usbpd_pm *pdpm = container_of(work, struct usbpd_pm,\n'
        '\t\t\t\t\tpm_work.work);\n'
        '\tint interval;\n'
        '\n',
        "pd_policy_manager workfunc interval variable",
    )

    replace_exact(
        pd,
        '\tif (!usbpd_pm_sm(pdpm) && pdpm->pd_active)\n'
        '\t\tschedule_delayed_work(&pdpm->pm_work,\n'
        '\t\t\t\tmsecs_to_jiffies(PM_WORK_RUN_INTERVAL));\n',
        '\tif (!usbpd_pm_sm(pdpm) && pdpm->pd_active) {\n'
        '\t\tif (ln8000_is_valid)\n'
        '\t\t\tinterval = PM_WORK_RUN_NORMAL_INTERVAL;\n'
        '\t\telse\n'
        '\t\t\tinterval = PM_WORK_RUN_CRITICAL_INTERVAL;\n'
        '\n'
        '\t\tschedule_delayed_work(&pdpm->pm_work,\n'
        '\t\t\t\tmsecs_to_jiffies(interval));\n'
        '\t}\n',
        "pd_policy_manager workfunc interval",
    )

    replace_exact(
        pd,
        '\tusbpd_check_cp_psy(pdpm);\n'
        '\tusbpd_check_cp_sec_psy(pdpm);\n'
        '\tusbpd_check_usb_psy(pdpm);\n',
        '\tusbpd_check_cp_psy(pdpm);\n'
        '\tusbpd_check_cp_sec_psy(pdpm);\n'
        '\tusbpd_check_ln8000_chg(pdpm);\n'
        '\tusbpd_check_usb_psy(pdpm);\n',
        "pd_policy_manager ln8000 detection call",
    )

    log("LN8000 charge pump port complete")


if __name__ == "__main__":
    main()
