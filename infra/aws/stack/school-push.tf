# Munaxa School phone notifications (munaxa-school#79, owner request of 26 Dec 2026: announcements
# and messages like Work, with Firebase Cloud Messaging as Work uses).
#
# Off by default. Turning it on adds FCM_SERVICE_ACCOUNT_JSON, the Google service account key, from
# the school-api bundle (<env>/school-api) like every other School secret. School needs no other
# setting: it sends pushes whenever that key is present.
#
# Order matters: ECS refuses to start a task whose secret names a JSON key the bundle version does
# not hold. So the owner first writes FCM_SERVICE_ACCOUNT_JSON into the school-api bundle with
# scripts/aws/owner/school-fcm-secret.sh (inside AWS, never through a chat or a file in a
# repository), pins the new version, then sets school_push_notifications = true. The key is a
# Google credential only: it can send pushes to this Firebase project and nothing else.

locals {
  school_push_secret_keys = var.school_push_notifications ? ["FCM_SERVICE_ACCOUNT_JSON"] : []
}
