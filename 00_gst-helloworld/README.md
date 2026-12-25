# Hello World

[GStreamer](https://gstreamer.freedesktop.org/) is a framework designed to handle multimedia flows. Media data travels from source elements (the producers) to sink elements (the consumers), passing through a series of intermediate elements performing all kinds of tasks. The set of all interconnected elements is called a pipeline.

Let's get started with this application. Instead of printing “hello world”, we are going to create a sound and send it to the audio output jack. You need to plug a speaker or headphone to 3.5 port to listen.

![Figure Hello World pipeline](figure.png)

## Development Environment

### Linux kernel version 5.10 and Yocto version 3.1 (Dunfell)

GStreamer: 1.16.3 (edited by Renesas).

### Linux kernel version 6.1 or 6.12 and Yocto version 5.0 (Scarthgap)

GStreamer: 1.22.12 (edited by Renesas).

## Application Content

+ [`main.c`](main.c)
+ [`Makefile`](Makefile)

### Walkthrough: [`main.c`](main.c)

#### Include header file

```c
#include <gst/gst.h>
```

You need to include `gst/gst.h` header file so that all functions and objects of GStreamer are properly defined.

#### Initialize GStreamer
```c
gst_init (&argc, &argv);
```

The first thing that always needs to do is initializing GStreamer library by calling `gst_init()`. This function will initialize all internal structures, check what plug-ins are available, and execute any command-line options intended for GStreamer. The GStreamer command-line options can be passed as application arguments.

#### Create pipeline
```c
pipeline = gst_parse_launch ("audiotestsrc num-buffers=100 ! autoaudiosink", NULL);
```
In GStreamer, you usually build the pipeline by manually assembling the individual elements like the [sample applications](../README.md#application-samples). For this application, the pipeline is simple and you do not need any advanced features. Therefore, you can take the shortcut: `gst_parse_launch()`. This function takes a textual representation of a pipeline and turns it into an actual pipeline.
The element audiotestsrc generates basic audio signals. It supports several different waveforms and allows to set the frequency and volume. The number of buffers to output before sending EOS (End-of-Stream) signal is set to 100. If not, the audio will not stop unless you press Ctrl-C to terminate the program.\
The element autoaudiosink is an audio sink that automatically detects an appropriate audio sink to use. In RZ Family MPUs, the audio sink is alsasink.

#### Play pipeline
```c
gst_element_set_state (pipeline, GST_STATE_PLAYING);
```
Every pipeline has an associated [state](https://gstreamer.freedesktop.org/documentation/plugin-development/basics/states.html). To start audio playback, the pipeline needs to be set to PLAYING state.

#### Wait until error or EOS
```c
bus = gst_element_get_bus (pipeline);
msg = gst_bus_timed_pop_filtered (bus, GST_CLOCK_TIME_NONE, GST_MESSAGE_ERROR | GST_MESSAGE_EOS);
```
`gst_element_get_bus()` retrieves the pipeline's bus, then `gst_bus_timed_pop_filtered()` will block until you receive either an error or EOS through that bus.\
Basically, the `bus` is an object responsible for delivering the generated messages (GstMessage) from the elements to the application. Note that the actual streaming of media is done in another thread. The application can always be stopped by pressing Ctrl-C in the console.
#### Clean up
```c
if (msg != NULL) {
  gst_message_unref (msg);
}

/* Out of the main loop, clean up nicely */
gst_object_unref (bus);
gst_element_set_state (pipeline, GST_STATE_NULL);
gst_object_unref (GST_OBJECT (pipeline));
```
At last, we need to do tidy up correctly after the pipeline ends:
-	 `gst_bus_timed_pop_filtered()` returns a message (GstMessage) which needs to be freed with `gst_message_unref()`.
-	 Setting the `pipeline` to the NULL state will make sure it frees any resources it has allocated.
-	 `gst_element_get_bus()` adds a reference to the `bus` that must be freed with `gst_object_unref()`.

#### Note

> Always read the documentation of the functions you use, to know if you should free the objects they return after using them.

## How to Build and Run GStreamer Application

This section shows how to cross-compile and deploy GStreamer _hello world_ application.

### How to Extract Renesas SDK
***Step 1***.	Install toolchain on a Host PC:
* RZ/G2L SMARC Evaluation Kit:
  ```sh
  $   sudo sh ./poky-glibc-x86_64-core-image-weston-aarch64-smarc-rzg2l-toolchain-*.sh
  ```
  Note:
  > This step installs the RZ/G2L toolchain in the environment VLP 3.0.x. If you want to install the RZ/G2L toolchain in the environment VLP 4.0.x, please use `./rz-vlp-glibc-x86_64-core-image-weston-cortexa55-smarc-rzg2l-toolchain-*.sh` instead.

* RZ/V2L SMARC Evaluation Kit:
  ```sh
  $   sudo sh ./poky-glibc-x86_64-core-image-weston-aarch64-smarc-rzv2l-toolchain-*.sh
  ```
  Note:
  > This step installs the RZ/V2L toolchain in the environment VLP 3.0.x. If you want to install the RZ/V2L toolchain in the environment AI SDK 7.xx, please use `./rz-vlp-glibc-x86_64-core-image-weston-cortexa55-smarc-rzv2l-toolchain-*.sh` instead.

* RZ/V2N Evaluation Board Kit:
  ```sh
  $   sudo sh ./poky-glibc-x86_64-core-image-weston-aarch64-rzv2n-evk-toolchain-*.sh
  ```
  Note:
  > This step installs the RZ/V2N toolchain in the environment AI SDK 5.xx. If you want to install the RZ/V2N toolchain in the environment AI SDK 6.xx, please use `./rz-vlp-glibc-x86_64-core-image-weston-cortexa55-rzv2n-evk-toolchain-*.sh` instead.

* RZ/V2H Evaluation Board Kit:
  ```sh
  $   sudo sh ./poky-glibc-x86_64-core-image-weston-aarch64-rzv2h-evk-ver1-toolchain-*.sh
  ```
  Note:
  > This step installs the RZ/V2H toolchain in the environment AI SDK 5.xx. If you want to install the RZ/V2H toolchain in the environment AI SDK 6.xx, please use `./rz-vlp-glibc-x86_64-core-image-weston-cortexa55-rzv2h-evk-toolchain-*.sh` instead.

* RZ/G3E SMARC Evaluation Kit:
  ```sh
  $   sudo sh ./rz-vlp-glibc-x86_64-core-image-weston-cortexa55-smarc-rzg3e-toolchain-*.sh
  ```

* RZ/G3L SMARC Evaluation Kit:
  ```sh
  $   sudo sh ./rz-vlp-glibc-x86_64-core-image-weston-cortexa55-smarc-rzg3l-toolchain-*.sh
  ```

* Hoperun Technology HiHope RZ/G2H platform:
  ```sh
  $   sudo sh ./rz-vlp-glibc-x86_64-core-image-weston-cortexa57-cortexa53-hihope-rzg2h-toolchain-*.sh
  ```

* Hoperun Technology HiHope RZ/G2N platform:
  ```sh
  $   sudo sh ./rz-vlp-glibc-x86_64-core-image-weston-cortexa57-hihope-rzg2n-toolchain-*.sh
  ```
Note:
> Sudo is optional in case user wants to extract SDK into a restricted directory (such as: _/opt/_)

***Step 2***.	Set up cross-compile environment:
* Linux kernel version 5.10 and Yocto version 3.1 (Dunfell):
  ```sh
  $   source /<Location in which SDK is extracted>/environment-setup-aarch64-poky-linux
  ```
* Linux kernel version 6.1 or 6.12 and Yocto version 5.0 (Scarthgap):
  ```sh
  $   source /<Location in which SDK is extracted>/environment-setup-cortexa*-poky-linux
  ```
Note:
>User needs to run the above command once for each login session.

### How to Build and Run GStreamer Application

***Step 1***.	Go to gst-helloworld directory:
```sh
$   cd $WORK/00_gst-helloworld
```

***Step 2***.	Cross-compile:
```sh
$   make
```
***Step 3***.	Copy all files inside this directory to _/usr/share_ directory on the target board:
```sh
$   scp -r $WORK/00_gst-helloworld/ <username>@<board IP>:/usr/share/
```
***Step 4***.	Run the application:
```sh
$   /usr/share/00_gst-helloworld/gst-helloworld
```

### Special instruction:
#### For RZ/G2H and RZ/G2N:
By default, audio is output via HDMI. Please use a monitor with built-in speakers or an audio output port.

Alternatively, to use a USB audio device, refer to the [instructions for RZ/G2H and RZ/G2N](../05_gst-audiorecord/README.md#for-rzg2h-and-rzg2n) in the Audio Record application.
