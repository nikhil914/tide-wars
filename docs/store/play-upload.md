# Automatic upload to Google Play

The **APK** workflow sends the signed bundle to the **internal testing** track, at the end of the job that builds it. Nothing goes to closed testing or production by itself: promote a release there in Play Console.

- Repository: `nikhil914/tide-wars`
- Package: `com.redbrickdev.tidewars`

## When it uploads

- When a run creates a new GitHub release: a merged `feature/*` pull request, a version tag, or a manual run with a new tag and the debug box unticked.
- On a manual run with a tag and **Send the bundle to Google Play internal testing** ticked. This always makes a release build. If the release already exists it is left as it is and only the upload runs.

It skips debug builds, builds without the upload key, and tags with a suffix such as `v1.15.0-beta`. It also skips, with a warning in the run, while either of the first two variables below is missing.

## Version codes

Play rejects a version code it has already seen, even from a deleted draft. The code comes from the version name (1.15.0 becomes 11500), so raise `config/version` in `project.godot` for every release and the code follows. Nothing else needs changing: `version/code` in `export_presets.cfg` is overwritten during the build. Keep the minor and patch numbers below 100.

1.14.3 (code 11403) was the first bundle, uploaded by hand.

## Setup

No key file is stored. GitHub signs in to Google Cloud with Workload Identity Federation, limited to this repository. The pool and the service account are shared with other apps: add only this app's provider and binding, and leave the others alone.

1. Google Cloud, in Cloud Shell. Fill in the first three lines:

   ```sh
   PROJECT_ID=<project id>
   POOL=<workload identity pool>
   SA=<service account email>
   REPO=nikhil914/tide-wars
   gcloud config set project "$PROJECT_ID"
   gcloud services enable androidpublisher.googleapis.com iamcredentials.googleapis.com sts.googleapis.com
   PROJECT_NUMBER=$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')
   gcloud iam workload-identity-pools providers create-oidc tide-wars \
     --location=global --workload-identity-pool="$POOL" \
     --issuer-uri="https://token.actions.githubusercontent.com" \
     --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository" \
     --attribute-condition="assertion.repository=='$REPO'"
   gcloud iam service-accounts add-iam-policy-binding "$SA" \
     --role=roles/iam.workloadIdentityUser \
     --member="principalSet://iam.googleapis.com/projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/$POOL/attribute.repository/$REPO"
   gcloud iam workload-identity-pools providers describe tide-wars \
     --location=global --workload-identity-pool="$POOL" --format='value(name)'
   ```

2. GitHub: repo Settings > Secrets and variables > Actions > **Variables**.

   | Variable | Value |
   | --- | --- |
   | `GCP_WORKLOAD_IDENTITY_PROVIDER` | Full provider name from the last command, ending in `/providers/tide-wars` |
   | `PLAY_SERVICE_ACCOUNT` | Service account email |
   | `PLAY_RELEASE_STATUS` | `draft` while the app has never been rolled out on any track. Delete it after the first rollout; the default is `completed` |

3. Play Console > Users and permissions > the service account > App permissions: add Tide Wars and allow **Release apps to testing tracks**.
4. The first bundle has to be uploaded by hand in Play Console, signed with the same upload key as the `RELEASE_*` secrets.

## Testing it

Raise `config/version` and merge a `feature/*` pull request, or go to Actions > **APK** > **Run workflow**, enter a new tag higher than the last upload and tick the Play box. That run also creates the GitHub release.

To retry a failed upload, run the workflow again with the same tag typed in and the Play box ticked. Under **Use workflow from**, pick that tag so the same code is built.

| Error | Meaning |
| --- | --- |
| Version code has already been used | Raise `config/version` |
| Only releases with status draft may be created on draft app | Set `PLAY_RELEASE_STATUS` to `draft` |
| The caller does not have permission | Step 3 is missing, or has not taken effect yet |
| Package not found | Step 4 is missing |

## Saving Actions minutes

Put `[skip ci]` in the commit message when only workflow files or docs change, and use a `ci/*` or `docs/*` branch. Never put it in the last commit of a `feature/*` branch: GitHub would skip the release run when that pull request is merged.
