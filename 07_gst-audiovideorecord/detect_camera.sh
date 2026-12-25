#!/bin/bash

# Copyright (c) 2023-2026 Renesas Electronics Corporation and/or its affiliates
# SPDX-License-Identifier: MIT-0

#*******************************************************************************************
#* FILENAME: detect_camera.sh
#*
#* DESCRIPTION:
#*   Detect 1 camera at a time.
#*   If more than 1 camera are connected, the camera having the smallest order of device names is detected.
#*   Example: 1st camera's device name: /dev/video8.
#*            2nd camera's device name: /dev/video10.
#*            -> The 1st camera is detected.
#*   This script can be used in combination with gst-videorecord application
#*   Example: ./gst-audiovideorecord $( ./detect_microphone.sh ) $( ./detect_camera.sh )
#*   A capture device which is in a media graph but is not linked to any source is skipped
#*   (for example, a VIN which is not linked to the MIPI camera by setup_MIPI_camera.sh).
#*
#* AUTHOR: Renesas Electronics Corporation and/or its affiliates       START DATE: 07/18/2023
#*
#* CHANGES:
#*
#*******************************************************************************************

# ---------- Define error code global variables ----------

ERR_NO_CAMERA=1
PROG_SUCCESS_CODE=0

# ---------- Define main function variables ----------

PROG_STAT=$PROG_SUCCESS_CODE

# ---------- Main function ----------

for DEV_NAME in $( ls -v /dev/video* )
do
  CHECK_CAMERA=$( v4l2-ctl -d $DEV_NAME --all | grep "Video Capture:" )

  if [ ! -z "$CHECK_CAMERA" ]
  then
    for MEDIA_DEV in /dev/media*
    do
      MEDIA_GRAPH=$( media-ctl -d $MEDIA_DEV --print-dot 2> /dev/null )
      ENTITY=$( echo "$MEDIA_GRAPH" | grep -F "\\n$DEV_NAME\"" | awk '{ print $1 }' )
      if [ ! -z "$ENTITY" ]
      then
        if ! echo "$MEDIA_GRAPH" | grep -E -- "-> $ENTITY( |$)" | grep -q -v "dashed"
        then
          CHECK_CAMERA=""
        fi
        break
      fi
    done
  fi

  if [ ! -z "$CHECK_CAMERA" ]
  then
    CAMERA_DEV=$DEV_NAME
    echo $CAMERA_DEV
    break
  fi
done

if [ -z $CAMERA_DEV ]
then
  PROG_STAT=$ERR_NO_CAMERA
fi

exit $PROG_STAT
