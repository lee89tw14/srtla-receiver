# Component versions and releases

The image bundles two components. The `Dockerfile` pins both:

| Build argument | Pins | Example |
|---|---|---|
| `SRTLA_REF` | the `lee89tw14/srtla` commit that `srtla_rec` is built from | `040ade79cb7529905ecdd9cc2fead93f58a1532b` |
| `SLS_TAG` | the `ghcr.io/lee89tw14/srt-live-server` release that `sls`, `libsrt` and `sls.conf` are copied from | `1.5.4` |
| `SLS_DIGEST` | the digest `SLS_TAG` had when it was pinned; the build pulls exactly this image even if the tag is pushed again later | `sha256:…` |

A release builds exactly these values. The release workflow passes no build arguments.

## Updating a component

1. Change the default of `SRTLA_REF` or `SLS_TAG` in the `Dockerfile`. Use a full commit hash for `SRTLA_REF` and a published release tag for `SLS_TAG`. Set `SLS_DIGEST` to that tag's digest: `docker buildx imagetools inspect ghcr.io/lee89tw14/srt-live-server:<tag> --format '{{.Manifest.Digest}}'`.
2. Merge to `main`.
3. Publish a GitHub release (see below).

To try another version without editing the file, pass it at build time, for example `docker build --build-arg SRTLA_REF=<commit or branch> --build-arg SLS_TAG=<tag> --build-arg SLS_DIGEST= .`. An empty `SLS_DIGEST` takes the tag as it is, which also allows a locally built sls image.

## Releasing

Publishing a GitHub release runs `.github/workflows/release.yml`. It builds `linux/amd64` and `linux/arm64` and pushes:

- `ghcr.io/lee89tw14/srtla-receiver:<release tag>`, always.
- `ghcr.io/lee89tw14/srtla-receiver:latest`, only when the release is not marked as a pre-release.

## Finding the source of an image

The image carries the component versions as labels:

```shell
docker image inspect ghcr.io/lee89tw14/srtla-receiver:<tag> \
  --format '{{json .Config.Labels}}'
```

`io.github.lee89tw14.srtla.revision` is the `srtla` commit. `srtla` is AGPL-3.0, so this label is how a user of the image finds the source it was built from.
