#!/usr/bin/env bash
set -eo pipefail

usage() {
  printf '用法：rosrun sonar_oculus %s [相机设备路径]\n' "${0##*/}"
}

if (( $# > 1 )); then
  usage >&2
  exit 2
fi
if [[ ${1:-} == -h || ${1:-} == --help ]]; then
  usage
  exit 0
fi

default_camera=/dev/v4l/by-id/usb-H264_USB_Camera_H264_USB_Camera_2020032801-video-index0
camera_device=${1:-$default_camera}
if [[ ! -c $camera_device ]]; then
  printf '找不到相机设备 %s，请检查 USB 连接。\n' "$camera_device" >&2
  exit 1
fi

sonar_pid=
probe_pid=
camera_pid=
cleanup() {
  local pid
  for pid in "$camera_pid" "$probe_pid" "$sonar_pid"; do
    if [[ -n $pid ]]; then
      kill -TERM "$pid" 2>/dev/null || true
    fi
  done
  wait
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

printf '启动声纳，等待第一条 ping（最多 45 秒）。\n'
roslaunch sonar_oculus sonar_oculus.launch \
  run_ranger:=false run_viewer:=true run_rqt:=true &
sonar_pid=$!

timeout 45s bash -c '
  until rostopic type /sonar_oculus_node/ping >/dev/null 2>&1; do
    sleep 1
  done
  exec rostopic echo -n 1 /sonar_oculus_node/ping/header
' >/dev/null &
probe_pid=$!

if ! wait "$probe_pid"; then
  printf '未收到声纳 ping，请检查上方的声纳日志。\n' >&2
  exit 1
fi
probe_pid=

printf '已收到声纳 ping，启动 USB 相机。\n'
rosrun usb_cam usb_cam_node __name:=usb_cam \
  _video_device:="$camera_device" _io_method:=mmap \
  _pixel_format:=mjpeg _image_width:=640 _image_height:=480 \
  _framerate:=30 _camera_frame_id:=usb_cam \
  2> >(sed -u '/^\[swscaler @ .*No accelerated colorspace conversion found/d' >&2) &
camera_pid=$!
wait "$camera_pid"
