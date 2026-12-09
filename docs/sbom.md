# Image SBOM

Every release attaches a CycloneDX SBOM per platform image, such as
`excalidraw-storage-backend-linux-amd64.cdx.json`, and signs it as an
attestation on that image's digest. `.github/workflows/sbom.yml` generates and
signs the SBOMs. `.github/sbom.json` sets the supplier, the license and the
packages each SBOM must list. The release run fails when one of them is
missing.

The release workflow applies the filters in `.github/scripts/sbom/`
(`set-root-component.jq` and `strip-emails.jq`) to the SBOM that Syft writes.
They are identical in every repository. `strip-emails.jq` removes the email
addresses that package authors list, keeps their names, and fails the run when
an address remains outside links and package IDs. A package without a version
keeps the version `UNKNOWN`. Syft reports one for an import path that holds its
own `package.json` inside an npm package, such as `rxjs/operators`, next to the
package itself.

A release on a fork publishes the image without an SBOM and shows a warning,
because the fork's `.github/sbom.json` still names the image and supplier of
this repository. To turn the SBOM on, set `images[].image` to the fork's image
and `supplier` to the fork's supplier. In any other repository, the release run
fails when `.github/sbom.json` does not list the built image.

List the platform digests of a release, then verify one:

```bash
docker buildx imagetools inspect ghcr.io/kitsteam/excalidraw-storage-backend:<tag>
gh attestation verify oci://ghcr.io/kitsteam/excalidraw-storage-backend@sha256:<platform digest> \
  --repo kitsteam/excalidraw-storage-backend \
  --predicate-type https://cyclonedx.org/bom \
  --signer-workflow kitsteam/excalidraw-storage-backend/.github/workflows/sbom.yml \
  --source-ref refs/tags/<tag>
```

Scan an SBOM with Grype:

```bash
gh release download <tag> --repo kitsteam/excalidraw-storage-backend --pattern '*.cdx.json'
grype sbom:excalidraw-storage-backend-linux-amd64.cdx.json
```
