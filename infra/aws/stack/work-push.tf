# Munaxa Work push notifications (munaxa-work ADR-0089, owner request and decision of 5 Dec 2026:
# Firebase Cloud Messaging directly).
#
# Off by default. Turning it on adds two things to the work-api task:
#
# - NOTIFICATIONS_PUSH_TRANSPORT = "fcm" in its environment, and
# - FCM_SERVICE_ACCOUNT_JSON, the Google service account key, from the work-api bundle
#   (<env>/work-api) like every other Work secret.
#
# Order matters: ECS refuses to start a task whose secret names a JSON key the bundle version does
# not hold, and Work refuses to boot with transport fcm and no key. So the owner first writes
# FCM_SERVICE_ACCOUNT_JSON into the work-api bundle (inside AWS, never through a chat or a file in a
# repository), then sets work_push_notifications = true, with a Work image that contains ADR-0089.
# The key is a Google credential only: it can send pushes to this Firebase project and nothing else.

locals {
  work_push_environment = var.work_push_notifications ? { NOTIFICATIONS_PUSH_TRANSPORT = "fcm" } : {}
  work_push_secret_keys = var.work_push_notifications ? ["FCM_SERVICE_ACCOUNT_JSON"] : []
}
