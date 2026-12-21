# Upstream ALSA UCM submission notes

English | [Русский](README.ru.md)

The two UCM files are already arranged in the target tree layout:

- `ucm2/Xiaomi/sweet/HiFi.conf`
- `ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`

To submit them to `https://github.com/sm7150-mainline/alsa-ucm-conf` (the source
of pmaports `alsa-ucm-conf-qcom-sm7150`):

```sh
cp -r packaging/upstream/alsa-ucm-conf/ucm2/. /path/to/alsa-ucm-conf/ucm2/
cd /path/to/alsa-ucm-conf
git checkout -b xiaomi-sweet-audio
git add ucm2/Xiaomi/sweet/HiFi.conf \
        ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf
git commit -m "ucm2: add Xiaomi Redmi Note 10 Pro (sweet) speaker config"
```

Suggested commit message:

```
ucm2: add Xiaomi Redmi Note 10 Pro (sweet) speaker config

Add HiFi configuration for the sweet sound card (Redmi Note 10 Pro).
Speaker playback uses both AW88263S amplifiers on PRIMARY_MI2S_RX:
left channel -> top speaker (0x34), right channel -> bottom speaker (0x35).
Keep amplifier hardware volume at 340 (-5 dB); PipeWire controls loudness.
Capture uses WCD9375 AMIC1/ADC1 -> SoundWire TX -> MultiMedia3 (hw:0,2)
as the Built-in Microphone device, WCD9375 AMIC3/ADC2 (MUX INP3) as Top
Microphone, and WCD9375 AMIC2/ADC2 (routed via TX SWR_ADC0 on sweet) as
Headset Microphone with JackControl "Mic Jack". Earpiece uses the top
AW88263S in the ACF Receiver profile with the bottom amp muted.
```

The same files can be sent to the upstream `alsa-project/alsa-ucm-conf` project;
check whether its `conf.d/sm8250` naming matches the target branch first. Card
matching relies on the `sm8250` sound card and the `Redmi Note 10 Pro` model
name, so it does not conflict with other SM7150 devices.

Also update `alsa-ucm-conf-qcom-sm7150` in pmaports to a commit that contains
these files (or use the `xiaomi-sweet-audio` add-on package until that happens).
