#!/usr/bin/python3
import math
import sys

import message_filters
import rospy
from sensor_msgs.msg import Image


def on_pair(sonar_image, camera_image):
    sonar_stamp = sonar_image.header.stamp.to_nsec()
    camera_stamp = camera_image.header.stamp.to_nsec()
    delta_ms = (camera_stamp - sonar_stamp) / 1_000_000
    rospy.loginfo_throttle(
        1.0,
        "同步配对：声纳 %d ns，相机 %d ns，相机减声纳 %+.2f ms",
        sonar_stamp,
        camera_stamp,
        delta_ms,
    )


def main():
    rospy.init_node("sync_sonar_camera")
    slop = rospy.get_param("~slop", 0.03)
    if not isinstance(slop, (int, float)) or not math.isfinite(slop) or slop <= 0:
        rospy.logfatal("~slop 必须是大于 0 的时间差，单位为秒。")
        return 2

    sonar_topic = rospy.get_param("~sonar_topic", "/sonar_oculus_node/image")
    camera_topic = rospy.get_param("~camera_topic", "/usb_cam/image_raw")
    subscribers = [
        message_filters.Subscriber(topic, Image, queue_size=5, buff_size=16 * 1024 * 1024)
        for topic in (sonar_topic, camera_topic)
    ]
    sync = message_filters.ApproximateTimeSynchronizer(
        subscribers, queue_size=20, slop=slop, allow_headerless=False
    )
    sync.registerCallback(on_pair)
    rospy.loginfo("订阅 %s 和 %s，同步容差 %.1f ms", sonar_topic, camera_topic, slop * 1000)
    rospy.spin()
    return 0


if __name__ == "__main__":
    sys.exit(main())
