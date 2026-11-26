# Publishing Tooltip Master

Pushing a version tag to GitHub runs `.github/workflows/release.yml`, which builds the zip and uploads it to CurseForge and Wago (and WoWInterface if you add it). Players who installed it through the CurseForge or Wago app then get the update automatically.

## One-time setup

### 1. Git and GitHub
1. Install [Git for Windows](https://git-scm.com/download/win) (GitHub Desktop is optional on top).
2. On github.com, create an empty repository called `TooltipMaster` (no README, no license, no .gitignore — this folder already has them).
3. In PowerShell, from this folder:
   ```powershell
   cd "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\TooltipMaster"
   git init -b main
   git add .
   git commit -m "Tooltip Master 1.2.0"
   git remote add origin https://github.com/<your-name>/TooltipMaster.git
   git push -u origin main
   ```
4. On GitHub: **Settings > Actions > General > Workflow permissions** → choose **Read and write permissions** and save. Without it the GitHub release step fails with "Resource not accessible by integration".

### 2. CurseForge
1. Create a World of Warcraft project at [authors.curseforge.com](https://authors.curseforge.com). New projects are reviewed before they go live.
2. Find the **Project ID** in the "About Project" box and add this line to `TooltipMaster.toc` (under `## Version`):
   ```
   ## X-Curse-Project-ID: 123456
   ```
3. Create an API token at [legacy.curseforge.com/account/api-tokens](https://legacy.curseforge.com/account/api-tokens).
4. On GitHub: **Settings > Secrets and variables > Actions > New repository secret**, name `CF_API_KEY`, value the token.

### 3. Wago (optional, but the Wago app is popular)
1. Create the project in the [Wago developer dashboard](https://addons.wago.io/developers) and copy its ID into the TOC:
   ```
   ## X-Wago-ID: AbCdEf12
   ```
2. Make an API token there and add it as the GitHub secret `WAGO_API_TOKEN`.

Any site whose ID or token is missing is simply skipped; the GitHub release (with the zip attached) is always made.

## Every release

1. Write what changed at the top of `CHANGELOG.md` under a new `## 1.3.0` heading.
2. Commit, then tag and push the tag:
   ```powershell
   git add .
   git commit -m "Tooltip Master 1.3.0"
   git push
   git tag -a v1.3.0 -m "v1.3.0"
   git push origin v1.3.0
   ```
3. Watch it run under the repository's **Actions** tab. When it's green, the new file is on CurseForge / Wago.

Use annotated tags (`git tag -a`): the packager uses them to work out the version and the changelog.

## Notes

- `## Version: @project-version@` in the TOC is filled in from the tag when packaging. Your own working copy in the AddOns folder shows `@project-version@` in game; that's expected.
- `## Interface: 16001` is what marks the upload as a WoW: Forever file. When Forever gets a new interface number, update it there.
- Don't also install Tooltip Master from CurseForge on this PC: it would overwrite this working folder (and its `.git`).
- Files listed under `ignore:` in `.pkgmeta` (README, PUBLISHING, .github) and dotfiles are left out of the zip.
