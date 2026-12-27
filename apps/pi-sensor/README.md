# apps/pi-sensor (Raspberry Pi / IoT Example)

Pure Dit sensor calibration (`adc_to_mv`) and PWM fan control (`fan_duty_pm`) reusing [`std/hal/adc.dt`](../../std/hal/adc.dt) and [`std/hal/pwm.dt`](../../std/hal/pwm.dt). Works on macOS ARM64, Linux ARM64 (Raspberry Pi), and bare-metal `no_std` MCUs.

```sh
./dit check apps/pi-sensor/sensor.dt
# Cross-compile for Raspberry Pi (Linux ARM64):
DIT_TARGET=linux-arm64 ./dit build apps/pi-sensor/sensor.dt build/pi_sensor_a64.o
# Or freestanding no_std MCU object (RP2040 / STM32):
./dit embedded thumbv6m apps/pi-sensor/sensor.dt build/pi_sensor_m0.o --sram 16
```
