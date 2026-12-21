# Заметки для отправки UCM в upstream

[English](README.md) | Русский

Два UCM-файла уже разложены в структуре целевого дерева:

- `ucm2/Xiaomi/sweet/HiFi.conf`
- `ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf`

Чтобы отправить их в `https://github.com/sm7150-mainline/alsa-ucm-conf` (источник
пакета pmaports `alsa-ucm-conf-qcom-sm7150`):

```sh
cp -r packaging/upstream/alsa-ucm-conf/ucm2/. /path/to/alsa-ucm-conf/ucm2/
cd /path/to/alsa-ucm-conf
git checkout -b xiaomi-sweet-audio
git add ucm2/Xiaomi/sweet/HiFi.conf \
        ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf
git commit -m "ucm2: add Xiaomi Redmi Note 10 Pro (sweet) speaker config"
```

Предлагаемое сообщение коммита:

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

Эти же файлы можно отправить в upstream проект `alsa-project/alsa-ucm-conf`;
предварительно проверьте, совпадает ли структура `conf.d/sm8250` в целевой
ветке. Сопоставление карты опирается на звуковую карту `sm8250` и модель
`Redmi Note 10 Pro`, поэтому конфигурация не конфликтует с другими устройствами
SM7150.

Также обновите `alsa-ucm-conf-qcom-sm7150` в pmaports до коммита с этими
файлами (либо используйте доп. пакет `xiaomi-sweet-audio`, пока обновления нет).
