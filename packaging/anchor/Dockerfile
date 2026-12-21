# SPDX-License-Identifier: GPL-3.0-only
# Build from the extracted Linux archive for this host architecture.
FROM scratch
COPY ecmpilot-anchor /usr/local/bin/ecmpilot-anchor
COPY LICENSE Go-LICENSE Go-PATENTS NOTICE.md /usr/share/doc/ecmpilot-anchor/
USER 65532:65532
EXPOSE 34125/tcp
ENTRYPOINT ["/usr/local/bin/ecmpilot-anchor"]
