// The program .obeya/build.sh builds when it is given no other: it exercises a few parts
// of codal-core (the scheduler, the message bus and events, the display, serial, the
// microphone's level detector) and tells over serial (115200 baud) what it sees.
#include "MicroBit.h"

MicroBit uBit;

static void onButton(MicroBitEvent e)
{
    const char *name = e.source == DEVICE_ID_BUTTON_A ? "A" : e.source == DEVICE_ID_BUTTON_B ? "B" : "A+B";
    uBit.serial.printf("button %s pressed\r\n", name);
    uBit.display.printAsync(name);
}

int main()
{
    uBit.init();
    uBit.serial.printf("\r\ncodal-core build check: started\r\n");

    uBit.messageBus.listen(DEVICE_ID_BUTTON_A, DEVICE_BUTTON_EVT_CLICK, onButton);
    uBit.messageBus.listen(DEVICE_ID_BUTTON_B, DEVICE_BUTTON_EVT_CLICK, onButton);
    uBit.messageBus.listen(DEVICE_ID_BUTTON_AB, DEVICE_BUTTON_EVT_CLICK, onButton);

    uBit.display.scroll("CODAL");

    while (true)
    {
        uBit.serial.printf("uptime %d s, temperature %d C, sound %d dB\r\n",
                           (int)(system_timer_current_time() / 1000), uBit.thermometer.getTemperature(),
                           (int)uBit.audio.levelSPL->getValue());
        uBit.sleep(1000);
    }
}
