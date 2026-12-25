# Send Streaming Video

Stream video.

![Figure send streaming video pipeline](figure.png)

## Development Environment

### Linux kernel version 5.10 and Yocto version 3.1 (Dunfell)

GStreamer: 1.16.3 (edited by Renesas).

### Linux kernel version 6.1 or 6.12 and Yocto version 5.0 (Scarthgap)

GStreamer: 1.22.12 (edited by Renesas).

## Application Content

+ [`main.c`](main.c)
+ [`Makefile`](Makefile)

### Walkthrough: [`main.c`](main.c)
>Note that this tutorial only discusses the important points of this application. For the rest of source code, please refer to section [Audio Play](../01_gst-audioplay/README.md).

#### UserData structure
```c
typedef struct tag_user_data
{
  GstElement *pipeline;
  GstElement *source;
  GstElement *demuxer;
  GstElement *parser;
  GstElement *parser_capsfilter;
  GstElement *payloader;
  GstElement *sink;

  const gchar *input_file;
  const gchar *ip_address;
} UserData;
```
This structure contains:
- Gstreamer element variables: `pipeline`, `source`, `demuxer`, `parser`, `parser_capsfilter`, `payloader`, `sink`. These variables will be used to create pipeline and elements as section [Create elements](#create-elements).
- Variable `input_file (const gchar)` to represent MP4 input file.
- Variable `ip_address (const gchar)` to represent IPv4 input address.

#### Command-line argument
```c
if (argc != ARG_COUNT) {
  g_print ("Invalid arugments.\n");
  g_print ("Format: %s <IP address> <path to MP4>.\n", argv[ARG_PROGRAM_NAME]);

  return -1;
}

if (!isValidIpAddress (argv[ARG_IP_ADDRESS])) {
  g_print ("IP is not valid\n");
  return -1;
}
```
This application accepts two command-line arguments as below:
-	 IPv4 address: If invalid, the application prints error and exits. Please refer to [Step 4](#how-to-build-and-run-gstreamer-application) to set and pass the address to it.
-	 A MP4 file’s location.

#### Create elements
```c
user_data.source = gst_element_factory_make ("filesrc", "file-src");
user_data.demuxer = gst_element_factory_make ("qtdemux", "mp4-demuxer");
user_data.parser = gst_element_factory_make ("h264parse", "h264-parser");
user_data.parser_capsfilter =
    gst_element_factory_make ("capsfilter", "parser-capsfilter");
user_data.payloader = gst_element_factory_make ("rtph264pay",
                          "h264-payloader");
user_data.sink = gst_element_factory_make ("udpsink", "stream-output");
```
To stream H.264 video, the following elements are used:
-	 Element `filesrc` reads data from a local file.
-	 Element `qtdemux` de-multiplexes an MP4 file into audio and video stream.
-	 Element `h264parse` parses H.264 video from byte-stream format to AVC format.
-	 Element `capsfilter` specifies video format video/x-h264, AVC, and au alignment.
-	 Element `rtph264pay` payload-encodes H264 video into RTP packets.
-	 Element `udpsink` sends UDP packets to the network

#### Set element’s properties
```c
g_object_set (G_OBJECT (data->source), "location", data->input_file, NULL);
g_object_set (G_OBJECT (data->payloader),
    "pt", PAYLOAD_TYPE, "config-interval", TIME, NULL);
g_object_set (G_OBJECT (data->sink),
    "host", data->ip_address, "port", PORT, NULL);
```
The `g_object_set()` function is used to set some element’s properties, such as:
-	 The `location` property of filesrc element which points to an MP4 file.
-	 The `pt` property of rtph264pay element which is the payload type of the packets. Because the input stream is H.264 AVC, this property must be in dynamic range from 96 to 127. For reference purpose, it is set to 96.
-	 The `config-interval` property of rtph264pay element which is the interval time to insert [SPS and PPS](https://www.quora.com/What-are-SPS-and-PPS-in-video-codecs). They contain data that are required by H.264 decoder. If lost, the receiver (such as: [Receive Streaming Video](../08_gst-receivestreamingvideo/README.md)) cannot reconstruct video frames. To avoid this issue, SPS and PPS will be sent for every 3 seconds.
-	 The host and port properties of udpsink element which are the IPv4 address and port to send the packets to. In this application, the port is hard-coded to 5000 while the address is provided by users.

```c
caps =
    gst_caps_new_simple ("video/x-h264", "stream-format", G_TYPE_STRING,
    "avc", "alignment", G_TYPE_STRING, "au", NULL);

g_object_set (G_OBJECT (data->parser_capsfilter), "caps", caps, NULL);
gst_caps_unref (caps);
```
Capabilities (short: `caps`) describe the type of data which is streamed between two pads.\
This application creates new cap `(gst_caps_new_simple)` which specifies data format video/x-h264, AVC, and au alignment. This cap is then added to caps property of capsfilter element `(g_object_set)`.\
Next, capsfilter is linked between h264parse and rtph264pay to negotiate the data format flowing through these 2 elements.
>Note that the cap should be freed with `gst_caps_unref()` if it is not used anymore.

## How to Build and Run GStreamer Application

This section shows how to cross-compile and deploy GStreamer _send streaming video_ application.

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

***Step 1***.	Go to gst-sendstreamingvideo directory:
```sh
$   cd $WORK/09_gst-sendstreamingvideo
```

***Step 2***.	Cross-compile:
```sh
$   make
```
***Step 3***.	Copy all files inside this directory to _/usr/share_ directory on the target board:
```sh
$   scp -r $WORK/09_gst-sendstreamingvideo/ <username>@<board IP>:/usr/share/
```
***Step4***.  Please configure IPv4 address (as below) before running this application:
```sh
$   ifconfig <Ethernet Interface> <IP address>
```

***Step 5***.	Run the application:
```sh
$   /usr/share/09_gst-sendstreamingvideo/gst-sendstreamingvideo <IP address> <path to MP4>
```
-  Input an IP address (192.168.5.237, for example) to which you would like to stream video like below:
   ```sh
   $   /usr/share/09_gst-sendstreamingvideo/gst-sendstreamingvideo 192.168.5.237 /home/media/videos/sintel_trailer-720p.mp4
   ```
- Note:
  - Download the input file `sintel_trailer-720p.mp4` as described in _Sintel_trailer/README.md_ file in media repository [(github.com/renesas-rz/media)](https://github.com/renesas-rz/media) and then place it in _/home/media/videos_.
  - This application works as a sender. For the receiver, please refer to [08_gst-receivestreamingvideo](../08_gst-receivestreamingvideo/).