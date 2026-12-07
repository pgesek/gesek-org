# gesek-org
You can do anything at https://gesek.org.

## Build

Needs [Hugo extended](https://github.com/gohugoio/hugo/releases) and
[Dart Sass](https://github.com/sass/dart-sass/releases) (`sass` or `dart-sass` on PATH) for the theme's SCSS.
On Ubuntu: `sudo snap install hugo dart-sass`.

```bash
hugo server     # local preview at http://localhost:1313
hugo --minify   # production build into public/
```

## Deploy

```bash
AWS_PROFILE=personal scripts/deploy.sh
```

Builds into `public/`, syncs it to the `gesek.org` S3 bucket and invalidates CloudFront
(`E1OQIWH0YLL4GO`). Fingerprinted CSS/JS get a one-year cache, everything else `no-cache`.
Files in the bucket that the build no longer produces are listed and only deleted after you
confirm (`DELETE=yes` to skip the prompt). `HUGO=/path/to/hugo` picks a specific Hugo binary.
