# Audio Video Play

Play H.264 video and MP3 audio file independently.

![Figure Audio Video Play pipeline](figure.png)

## Development Environment

### Linux kernel version 5.10 and Yocto version 3.1 (Dunfell)

GStreamer: 1.16.3 (edited by Renesas).

### Linux kernel version 6.1 or 6.12 and Yocto version 5.0 (Scarthgap)

GStreamer: 1.22.12 (edited by Renesas).

## Application Content

+ [`main.c`](main.c)
+ [`Makefile`](Makefile)

### Walkthrough: [`main.c`](main.c)
>Note that this tutorial only discusses the important points of this application. For the rest of source code, please refer to section [Audio Play](../01_gst-audioplay/README.md) and [Video Play](../02_gst-videoplay/README.md).

#### Command-line argument
```c
  if (argc != ARG_COUNT){
    g_printerr ("Error: Invalid arugments.\n");
    g_printerr ("Usage: %s <MP3 file> <H264 file> \n", argv[ARG_PROGRAM_NAME]);
    return -1;
  }
```
This application accepts 2 command-line arguments which point to an MP3 file and a H.264 file.

#### CustomData structure
```c
typedef struct _CustomData
{
  GMainLoop *loop;
  int loop_reference;
  GMutex mutex;
  const char *video_ext;
  struct wayland_t *wayland_handler;
  struct screen_t *main_screen;
} CustomData;
```
This structure contains:
-	 Variable `loop (GMainLoop)`: An opaque data type to represent the main [event loop](https://en.wikipedia.org/wiki/Event_loop) of a Glib application.
-	 Variable `loop_reference (int)`: An integer variable to represent the number of PLAYING pipelines available. It is managed by mutex structure which controls GStreamer object release and program termination.
-	 Variable `mutex (GMutex)`: An opaque data type to represent [mutex](https://en.wikipedia.org/wiki/Lock_(computer_science)) (mutual exclusion). It can be used to protect data from critical section.
-	 Variable `video_ext (char)`: A string variable to represent video extension.
-	 Variable `wayland_handler (wayland_t)`: A pointer to wayland_t structure to contain list of monitors.
-	 Variable `main_screen (screen_t)`: A pointer to screen_t structure to contain monitor information, such as: (x, y), width, and height.

#### Initialize CustomData structure
```c
shared_data.loop = g_main_loop_new (NULL, FALSE);
```
This function creates a new [GMainLoop](https://docs.gtk.org/glib/main-loop.html) structure with default (NULL) context `(GMainContext)`.\
Basically, the main event loop manages all the available sources of events. To allow multiple independent sets of sources to be handled in different threads, each source is associated with a `GMainContext`. A `GMainContext` can only be running in a single thread, but sources can be added to it and removed from it from other threads.\
The application will use GMainLoop to catch events and signals from 2 independent GStreamer pipelines. One plays a video and the other plays an MP3 audio file.
```c
shared_data.loop_reference = 0;
```
At this point, variable `loop_reference` is set to 0 to indicate that there are no running pipelines available.
```c
g_mutex_init (&shared_data.mutex);
```
This function initializes a [GMutex](https://docs.gtk.org/glib/union.Mutex.html) so that it can be used. The structure protects loop_reference from read/write access of GStreamer threads.\
Please use [g_mutex_clear()](https://docs.gtk.org/glib/method.Mutex.clear.html) if the mutex is no longer needed.
```c
shared_data.video_ext = video_ext;
```
Variable `video_ext` contains the extension of video input file to create suitable `video_parser` and `video_decoder`
```c
shared_data.main_screen = main_screen;
```
Variable `main_screen` contains the resolution of screen to scale video to full-sreen.
#### Audio pipeline
```c
guint
create_audio_pipeline (GstElement ** p_audio_pipeline,
    const gchar * input_file, CustomData * data)
```
Basically, the audio pipeline is just like [Audio Play](../01_gst-audioplay/README.md) except it uses `gst_bus_add_watch()` instead of `gst_bus_timed_pop_filtered()` to receive messages (such as: error or EOS (End-of-Stream)) from `bus_call()` asynchronously.
```c
bus = gst_pipeline_get_bus (GST_PIPELINE (*p_audio_pipeline));
audio_bus_watch_id = gst_bus_add_watch (bus, bus_call, data);
gst_object_unref (bus);
```
>Note that the bus should be freed with `gst_caps_unref()` if it is not used anymore.

#### Video pipeline
```c
guint
create_video_pipeline (GstElement ** p_video_pipeline,
    const gchar * input_file, CustomData * data)
```
Basically, the video pipeline is just like Video Play except it uses `gst_bus_add_watch()` instead of `gst_bus_timed_pop_filtered()` to receive messages (such as: error or EOS (End-of-Stream)) from `bus_call()` asynchronously.
```c
bus = gst_pipeline_get_bus (GST_PIPELINE (*p_video_pipeline));
video_bus_watch_id = gst_bus_add_watch (bus, bus_call, data);
gst_object_unref (bus);
```
>Note that the bus should be freed with `gst_caps_unref()` if it is not used anymore.
#### Function bus_call()
```c
static gboolean bus_call (GstBus * bus, GstMessage * msg, gpointer data)
```
This function will be called if either audio or video pipeline posts messages to bus.
```c
try_to_quit_loop ((CustomData *) data);
```
>Note that `bus_call()` only processes error and EOS messages. Moreover, no matter what the messages are, it will eventally call `try_to_quit_loop()` to try exiting main loop.

#### Create pipelines
```c
create_audio_pipeline (&audio_pipeline, input_audio_file, &shared_data);
create_video_pipeline (&video_pipeline, input_video_file, &shared_data);
```
Above lines of code create 2 pipelines, one plays MP3 audio and the other displays H.264.

#### Play pipelines
```c
int main (int argc, char *argv[])
{
  play_pipeline (audio_pipeline, &shared_data);
  play_pipeline (video_pipeline, &shared_data);
}
bool play_pipeline (GstElement * pipeline, CustomData * p_shared_data)
{
  g_mutex_lock (&p_shared_data->mutex);
  ++(p_shared_data->loop_reference);
  if (gst_element_set_state (pipeline,
          GST_STATE_PLAYING) == GST_STATE_CHANGE_FAILURE) {
    g_printerr ("Unable to set the pipeline to the playing state.\n");
    --(p_shared_data->loop_reference);
    gst_object_unref (pipeline);
  }
  g_mutex_unlock (&p_shared_data->mutex);
}
```

Basically, this function sets the state of `pipeline` to PLAYING. If successful, it will increases `loop_reference` to indicate that there is 1 more running pipeline. Note that the variable must be 2 for this application to play both audio and video.

#### Run main loop
```c
g_main_loop_run (shared_data.loop);
```
This function runs main loop until `g_main_loop_quit()` is called on the `loop` (context NULL). In other words, it will make the context check if anything it watches for has happened. For example, when a message has been posted on the bus (`gst_element_get_bus`), the default main context will automatically call `bus_call()` to notify the message.

#### Stop pipelines
```c
static void try_to_quit_loop (CustomData * p_shared_data)
{
  g_mutex_lock (&p_shared_data->mutex);
  --(p_shared_data->loop_reference);
  if (0 == p_shared_data->loop_reference) {
    g_main_loop_quit ((p_shared_data->loop));
  }
  g_mutex_unlock (&p_shared_data->mutex);
}
```
The main event loop will stop only if variable `loop_reference` reaches to 0. This means the application will exit when both audio and video pipeline stopped. Also note that mutex is used to prevent GStreamer threads from reading incorrect value of `loop_reference`.

## How to Build and Run GStreamer Application

This section shows how to cross-compile and deploy GStreamer _audio video play_ application.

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

***Step 1***.	Go to gst-audiovideoplay directory:
```sh
$   cd $WORK/13_gst-audiovideoplay
```

***Step 2***.	Cross-compile:
```sh
$   make
```
***Step 3***.	Copy all files inside this directory to _/usr/share_ directory on the target board:
```sh
$   scp -r $WORK/13_gst-audiovideoplay/ <username>@<board IP>:/usr/share/
```
***Step 4***.	Run the application:

-  Download the audio input file `renesas-bigideasforeveryspace.mp3` from _Renesas/audios_ in media repository [(github.com/renesas-rz/media)](https://github.com/renesas-rz/media) then place it in _/home/media/audios_.
-  In the same way, download the video input file `vga1.h264` from _Renesas/videos_ in media repository [(github.com/renesas-rz/media)](https://github.com/renesas-rz/media) then place it in _/home/media/videos_.
```sh
$   /usr/share/13_gst-audiovideoplay/gst-audiovideoplay /home/media/audios/renesas-bigideasforeveryspace.mp3 /home/media/videos/vga1.h264
```
### Special instruction:
To set the playback volume: please use the alsamixer or amixer tool. Reference: https://en.wikipedia.org/wiki/Alsamixer
> A short guide that how to use alsamixer (https://wiki.ubuntu.com/Audio/Alsamixer).

#### For RZ/V2H and RZ/V2N:
> Please refer to **Appendix F How to Configure and Utilize Audio** in the **RZ/V2H Group and RZ/V2N Group Linux Interface Specification GStreamer User's Manual: Software, Revision 2.01** (r01us0653ej0201-rzv2h_rzv2n_GStreamer_UME.pdf) (or later)

#### For RZ/G2H and RZ/G2N:
By default, audio is output via HDMI. Please use a monitor with built-in speakers or an audio output port.

Alternatively, to use a USB audio device, refer to the [instructions for RZ/G2H and RZ/G2N](../05_gst-audiorecord/README.md#for-rzg2h-and-rzg2n) in the Audio Record application.