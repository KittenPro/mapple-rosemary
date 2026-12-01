/*
 * MT6785 (rosemary) bring-up stubs.
 *
 * The common tree calls the MT6781 layer's cpufreq, audio, SCP, camera and GPU
 * probe entry points by name. Until the MT6785 register work exists, these
 * replacements answer every call without touching hardware: cpufreq stays at
 * the loader's frequency, audio/SCP/camera/GPU report "not started".
 *
 * The function names are the MT6781 ABI, not MT6785 code. They are here so a
 * kernel can link and boot to UART, UFS and display; each one must be replaced
 * by an MT6785 driver before the feature it backs is used. Nothing in this file
 * writes a register.
 */
#include <stdbool.h>
#include <stdint.h>
#include <kern/clock.h>
#include <kern/misc_protos.h>
#include <machine/machine_routines.h>

/* No libkern.h/systm.h here: in the osfmk component they pull BSD headers that
 * conflict with osfmk/libsa. The message is copied by hand instead. */
static size_t
say(char *out, size_t len, const char *what)
{
	static const char prefix[] = "mt6785: ";
	static const char suffix[] = " driver not ported";
	size_t i = 0, j;

	if (len == 0) {
		return 0;
	}
	for (j = 0; prefix[j] != 0 && i + 1 < len; j++) {
		out[i++] = prefix[j];
	}
	for (j = 0; what[j] != 0 && i + 1 < len; j++) {
		out[i++] = what[j];
	}
	for (j = 0; suffix[j] != 0 && i + 1 < len; j++) {
		out[i++] = suffix[j];
	}
	out[i] = 0;
	return i;
}

/* ---- cpufreq (osfmk/arm64/mt6781_cpufreq.c) ---- */

void
mt6781_cpufreq_start(void)
{
}

void
mt6781_cpufreq_ui_activity(void)
{
}

void
mt6781_cpufreq_set_lowpower(__unused int on)
{
}

void
mt6781_cpufreq_set_thermal_cap(__unused int idx)
{
}

int
mt6781_cpufreq_thermal_cap(void)
{
	return 0;
}

void
mt6781_cpufreq_boost_stats(int *on, uint64_t *starts, uint64_t *ms, uint64_t *signals)
{
	*on = 0;
	*starts = 0;
	*ms = 0;
	*signals = 0;
}

void
mt6781_cpufreq_link(__unused const char *args, char *out, size_t len)
{
	(void)say(out, len, "cpufreq");
}

/* ---- audio AFE (osfmk/arm64/mt6781_afe.c) ---- */

void
mt6781_gpio_pin(__unused uint32_t pin, uint32_t *mode, bool *output, bool *high)
{
	*mode = 0;
	*output = false;
	*high = false;
}

void
mt6781_afe_status(void)
{
}

bool
mt6781_afe_up(void)
{
	return false;
}

bool
mt6781_afe_dl1_start(volatile uint32_t **ring, uint32_t *bytes)
{
	*ring = 0;
	*bytes = 0;
	return false;
}

uint32_t
mt6781_afe_dl1_position(void)
{
	return 0;
}

void
mt6781_afe_dl1_stop(void)
{
}

bool
mt6781_afe_ul_start(volatile uint32_t **ring, uint32_t *bytes)
{
	*ring = 0;
	*bytes = 0;
	return false;
}

uint32_t
mt6781_afe_ul_position(void)
{
	return 0;
}

void
mt6781_afe_ul_stop(void)
{
}

void
mt6781_afe_down(void)
{
}

/* ---- SCP (osfmk/arm64/mt6781_scp.c) ---- */

bool
mt6781_scp_map(void)
{
	return false;
}

uint32_t
mt6781_scp_cfg(__unused uint32_t off)
{
	return 0;
}

uint32_t
mt6781_scp_sram(__unused uint32_t off)
{
	return 0;
}

uint32_t
mt6781_scp_clock(void)
{
	return 0;
}

bool
mt6781_scp_clock_26m(void)
{
	return false;
}

bool
mt6781_scp_run(void)
{
	return false;
}

bool
mt6781_scp_send(__unused uint32_t id, __unused const void *data, __unused uint32_t len)
{
	return false;
}

bool
mt6781_scp_recv(__unused uint32_t *id, __unused void *data, __unused uint32_t *len, __unused uint32_t max)
{
	return false;
}

/* ---- camera (osfmk/arm64/mt6781_cam.c) ---- */

size_t
mt6781_cam_status(char *out, size_t len)
{
	return say(out, len, "camera");
}

size_t
mt6781_cam_mclk_src(char *out, size_t len, bool *ok)
{
	*ok = false;
	return say(out, len, "camera MCLK");
}

size_t
mt6781_cam_pin(__unused int op, char *out, size_t len, bool *ok)
{
	*ok = false;
	return say(out, len, "camera pin");
}

/* ---- GPU (osfmk/arm64/mtk_gpu_probe.c) ---- */

void
mtk_gpu_probe_link(__unused const char *args, char *out, size_t len)
{
	(void)say(out, len, "GPU");
}
