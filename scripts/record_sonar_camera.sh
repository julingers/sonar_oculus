#!/usr/bin/env bash
set -eo pipefail

usage() {
  printf '用法：rosrun sonar_oculus %s [录制秒数|continuous]\n' "${0##*/}"
  printf '默认录制 30 秒。continuous 模式按 Ctrl+C 结束。\n'
  printf '录制文件保存在当前目录。\n'
}

duration=${1:-30}
if (( $# > 1 )); then
  usage >&2
  exit 2
fi

record_options=(--lz4)
case "$duration" in
  -h|--help)
    usage
    exit 0
    ;;
  continuous)
    ;;
  *)
    if [[ ! $duration =~ ^[1-9][0-9]*$ ]]; then
      usage >&2
      exit 2
    fi
    record_options+=("--duration=$duration")
    ;;
esac

if ! command -v rostopic >/dev/null || ! command -v rosbag >/dev/null; then
  printf '找不到 ROS 命令，请先 source 工作空间的 setup.bash。\n' >&2
  exit 1
fi

topics=(
  /usb_cam/image_raw
  /usb_cam/camera_info
  /sonar_oculus_node/ping
  /sonar_oculus_node/image
)

if ! active_topics=$(rostopic list); then
  printf '无法连接 ROS master，请先启动声纳和相机节点。\n' >&2
  exit 1
fi

for topic in "${topics[@]}"; do
  if ! grep -Fxq -- "$topic" <<< "$active_topics"; then
    printf '找不到话题 %s，请检查声纳和相机节点。\n' "$topic" >&2
    exit 1
  fi
done

bag="$PWD/sonar_camera_$(date +%Y%m%d_%H%M%S_%3N).bag"
printf '录制到 %s\n' "$bag"
rosbag record "${record_options[@]}" -O "$bag" "${topics[@]}"
rosbag info "$bag"
