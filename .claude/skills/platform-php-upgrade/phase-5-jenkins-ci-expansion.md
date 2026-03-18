### Phase 5: Platform Backend Installation on Jenkins

> Expand Jenkins CI to run all platform-backend jobs (builds, tests, analysis) on PHP_TARGET as well, including the necessary Docker images and job definitions.

This phase creates two sequential PRs: first in the Docker repository (to create the images), then in infra-ci (to register the new PHP version in the Jenkins job matrix).

---

#### Part A — Docker Images

##### Step A1 — Discover existing image variants for PHP_SOURCE

List the contents of `dockerfiles/php/` in `BrandEmbassy/docker` and identify all directories that start with `PHP_SOURCE-` (e.g., `8.2-amazon`, `8.2-debian-bullseye-ci-tests`, etc.).

These directories represent all tiers (base, ci-tests, ci-tests-xdebug) and OS flavors (amazon, debian-bullseye, debian-bookworm, etc.) currently in use. This is the **reference set** — the PHP_TARGET images must match it exactly.

##### Step A2 — Audit PHP_TARGET image variants

From the same listing, identify directories starting with `PHP_TARGET-`. For each PHP_SOURCE variant, check whether a corresponding PHP_TARGET variant:

- **Does not exist** → needs to be created (Step A3)
- **Exists but differs from the PHP_SOURCE variant** → needs to be corrected (Step A3). Compare Dockerfiles, .env files, extensions, and configuration files line-by-line against the PHP_SOURCE reference. Any difference beyond the PHP version number itself (e.g., missing extensions, different base image tiers, incomplete configuration, missing files) means the image is not production-ready and must be brought in line.

Only if a PHP_TARGET variant exists **and** is a faithful 1:1 mirror of the PHP_SOURCE variant (differing only in the PHP version references) can it be considered complete.

##### Step A3 — Create or correct image variants

For each PHP_SOURCE variant that needs a new or corrected PHP_TARGET counterpart:

- Create (or overwrite) the directory `dockerfiles/php/<PHP_TARGET>-<variant>` mirroring the PHP_SOURCE version
- Copy the Dockerfile, Makefile, .env, src/, and any other files from the PHP_SOURCE variant
- Update PHP version references (in Dockerfile `FROM` lines, .env files, etc.) to point to PHP_TARGET
- **Do NOT change anything else.** The Dockerfiles, PHP extensions, configurations, entrypoints, and all other settings must be conceptually 1:1 with the PHP_SOURCE variant. No functionality should be added, removed, or modified.

**HALT condition:** If any aspect of the Docker image cannot be directly mirrored for PHP_TARGET (e.g., an extension is not available for the target version, a base image doesn't exist, a configuration syntax changed), **halt the skill immediately**. Explain thoroughly what the incompatibility is and give the user space to provide instructions on how to proceed.

##### Step A4 — Create the Docker PR

Create a PR on `BrandEmbassy/docker` with all new/corrected image directories.

Title format: `JIRA_TICKET_ID feat: add PHP PHP_TARGET Docker images`

##### Step A5 — Wait for image builds

Notify the user:
- The Docker PR must be merged
- After merging, the Docker images must be **built in Jenkins** so they are pushed to ECR
- The subsequent Part B depends on these images being available in ECR

**This phase cannot continue until the user confirms the images are built and pushed to ECR.**

---

#### Part B — Jenkins Job Definitions

**IMPORTANT:** infra-ci serves as an umbrella for many repositories (microservices, channel-integrations, etc.). This phase **only** modifies the platform-backend configuration. Do not touch any other repository's job definitions or shared PHP version settings.

##### Step B1 — Find the platform-backend PHP version matrix definition

In `BrandEmbassy/infra-ci`, locate the central place where PHP versions for **platform-backend specifically** are defined. Look for a list/array variable that holds PHP version strings and is used to generate the platform-backend Jenkins job matrix.

As of writing, this is the `phpVersions` variable in the PlatformBackend build definition file, but the file path and variable name may have changed. Search for it by looking for:
- Groovy files under `src/jobdsl/jobs/` that reference platform-backend
- List variables containing PHP version strings (e.g., `['8.2']`)
- Variables that are used to parameterize platform-backend job generation (build, test, analysis jobs)

Verify that the variable you find is scoped to platform-backend and not shared across other projects.

##### Step B2 — Add PHP_TARGET to the matrix

Add PHP_TARGET to the PHP versions list. Note the comment in the source: **order of items matters** — the first entry is used as the main/default version for docker tagging and tests. Add PHP_TARGET as an **additional** entry, not as the first/primary one. The existing PHP_SOURCE should remain the primary version.

For example, if the current definition is:
```groovy
final static List<String> phpVersions = ['8.2']
```
Change it to:
```groovy
final static List<String> phpVersions = ['8.2', '8.4']
```

##### Step B3 — Create the infra-ci PR

Create a PR on `BrandEmbassy/infra-ci`.

Title format: `JIRA_TICKET_ID feat: add PHP PHP_TARGET to platform-backend Jenkins matrix`

##### Step B4 — Wait for user confirmation

After the PR is merged, notify the user:
- The **Jenkins seed job must be re-run** to generate the new build/test jobs from the updated definition. Without re-running the seed job, the new PHP version will not appear in Jenkins.

This phase is considered **finished** once the user confirms:
1. The infra-ci PR is merged
2. The Jenkins seed job has been re-run
3. The new jobs are visible in Jenkins
