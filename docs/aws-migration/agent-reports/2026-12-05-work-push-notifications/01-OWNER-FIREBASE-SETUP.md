# Owner guide: switch on Work push notifications (about 15 minutes)

You do three short things: make the Firebase project, make one key, and put that key into AWS with a
script. **The key file never goes to Claude, a chat or email.** The four app settings in step 4 are
not secret (they ship inside the app), so you can paste them in the thread.

## A. The Firebase project (Google)

1. Open <https://console.firebase.google.com> and sign in with the Google account Munaxa uses.
2. **Create a project** → name it `munaxa-work` → turn **Google Analytics off** → **Create project**.
3. On the project page click the **Android** icon ("Add app"):
   - Android package name: `com.munaxa.work`
   - App nickname: `Munaxa Work`
   - Leave the SHA-1 empty → **Register app**.
4. Click **Download google-services.json**. Open the file in Notepad/TextEdit and copy these four
   values into the thread for Claude (not secret):
   - `project_id`
   - `project_number`
   - `mobilesdk_app_id`
   - `current_key`

   Then click **Next**, **Next**, **Continue to console** (skip the code steps; Claude did them).

## B. The sending key (Google Cloud), only for push

5. Open <https://console.cloud.google.com/iam-admin/serviceaccounts> and pick the project
   `munaxa-work` at the top.
6. **Create service account** → name `munaxa-work-push` → **Create and continue** → role:
   type "Firebase Cloud Messaging API Admin" and pick it → **Continue** → **Done**.
   (Do not use the account named `firebase-adminsdk-...`: it can do much more than send pushes. The
   script refuses it.)
7. Click `munaxa-work-push` → **Keys** tab → **Add key** → **Create new key** → **JSON** →
   **Create**. A file downloads. Do not open or send it.

## C. Put the key into AWS (CloudShell)

8. Sign in to the AWS console as you usually do, region **Europe (Frankfurt)**, and open
   **CloudShell** (the `>_` icon at the top).
9. In CloudShell: **Actions → Upload file** → choose the key file from step 7.
10. Paste these lines (Claude puts the exact script link in the thread after this PR is merged):

    ```bash
    curl -fsSLO https://raw.githubusercontent.com/munaxa/munaxa-platform/main/scripts/aws/owner/work-fcm-secret.sh
    ls ~/*.json
    ```

11. Run the script with the file name the `ls` line showed, and type `ADD` when it asks:

    ```bash
    /bin/bash -p ./work-fcm-secret.sh add-key ~/THE-FILE-NAME.json
    ```

12. It ends with `ADDED VERIFIED` and a line starting `version_id`. Send Claude **only** the
    `version_id` and `changed_key` lines. The script deletes the uploaded file itself; also delete
    the downloaded copy from your computer's Downloads folder.

If anything prints `ABORT`, nothing was written unless it says otherwise; send Claude the ABORT lines.

## Then Claude does the rest

Pins the new secret version for Testing, switches push on, puts the step-4 values into the app build,
deploys Work and publishes the new APK. You approve the Testing update as usual, install the new APK,
and allow notifications when the app asks.
