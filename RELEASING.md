# Release checks

Push and pull request runs build the pinned CLI revision and test the packaged binary against Collie. The workflow downloads the uploaded artifact and compares both files byte for byte. To check the registry installation after publication, run **Test on Collie** manually with **registry** enabled.

## Release Basset Action

Use **Actions → Release Basset Action** on main. Action and CLI versions are independent.

- **source-preview** tests the current source pin on Collie. **registry-preview** checks a published CLI without opening a PR.
- Once the first [Basset CLI release](https://github.com/lorenzh/basset/releases) is available, run **prepare**. Later pushes to main automatically refresh `release/next`. Reserve this branch for the bot. Enable “Allow GitHub Actions to create and approve pull requests” with read-only default permissions.
- The workflow defaults to the latest stable CLI. You can specify an exact CLI version for a manual run. Review the pin again after any automatic refresh. The first action version is 0.1.0. Subsequent releases default to patch. Use **prepare** to select minor or major.
- Check the changelog, pin and CI. Squash-merge the release PR against the latest main and wait for tagging before merging other changes. The workflow never approves or merges the PR. It verifies the npm archive against the CLI release asset, checks the Collie report and tags the tested merge commit. Pin consumers to that commit.

No npm token is required. ## GitHub Marketplace

Use the [GitHub publishing guide](https://docs.github.com/en/actions/how-tos/create-and-publish-actions/publish-in-github-marketplace). Keep Marketplace publication separate from the automated GitHub release.

1. Review the release PR, including the CLI version, SHA-512 digest and Collie checks. Merge after release approval and wait for the automated tag and GitHub release.
2. Check the tagged action metadata and README. Open the corresponding release in the GitHub release editor. Confirm that GitHub accepts the action name and metadata before enabling Marketplace publication. Never replace a released tag.
3. Choose **Testing** as the primary category and **Code quality** as the secondary category if offered. Review the Marketplace terms and complete publication with the owner account.
4. Verify the public listing and run the README example against the released version. Keep the example pinned to a verified release.

Suggested listing copy for the first Marketplace release

> Preview which agent skills a pull request affects, then download an HTML plan and machine-readable JSON. Planning needs no model credentials. Run live evaluations with compatible ACP agents on trusted branches.
