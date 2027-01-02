# Failures: Environment

Traps about dev servers, tunnels, deploys, git and outside tools. One page of the trap ledger: the index and the rules for every item are in `failures.md`.

### F2
Name: Empty FigJam from generate_diagram
Trap: The `generate_diagram` tool can report success while producing an empty FigJam file.
Shows up as: A FigJam link that opens to a blank board after a successful tool response.
Instead: Open the result and confirm it has content before reporting it done. If it is empty, rebuild the diagram by another route and say so.
Source: plan
Status: checked

### F19
Name: Tunneled Next.js dev app never hydrates
Trap: Next.js dev blocks cross-origin dev resources, so an app opened through a tunnel renders HTML but never hydrates.
Shows up as: A page that looks right and does nothing when clicked.
Instead: Set `allowedDevOrigins` to include `*.trycloudflare.com`.
Source: log:E16
Status: checked

### F21
Name: Case mismatch that only breaks on Vercel
Trap: macOS is case-insensitive and Vercel is not, so a wrongly cased import or asset path works locally and fails when deployed.
Shows up as: A missing file or module on the deployed build that is fine on the laptop.
Instead: Reference the exact committed case, and verify it with `git ls-files`.
Source: log:E16
Status: checked

### F23
Name: Stale assets through a quick tunnel
Trap: Cloudflare caches assets by URL when no cache headers are sent, so a quick tunnel keeps serving old files.
Shows up as: A change that does not appear through the tunnel while the local server shows it.
Instead: Bump `?v=N` on the asset URL, or send `no-store`.
Source: log:E16
Status: checked

### F31
Name: Dev server refuses the tunnel hostname
Trap: A dev server opened through the `devup` Cloudflare tunnel checks the Host header and rejects the tunnel's hostname. Vite and Storybook each have their own allow list.
Shows up as: Localhost works, and the tunnel link shows a blocked message. Vite answers "Blocked request" and says the host is not allowed. Storybook answers "Invalid host" (seen on Storybook 10.6.8). Next serves the page but never hydrates, which is F19.
Instead: Allow the tunnel domain in the host's dev config: `.trycloudflare.com` in Vite's `server.allowedHosts`, and in `core.allowedHosts` in `.storybook/main` (read only at startup, so restart Storybook). While a tunnel to Storybook is up, anyone with the link can reach its MCP endpoint.
Source: log:F8
Status: checked

### F64
Name: Type baseline taken without the generated types
Trap: The type baseline is taken with bare `tsc --noEmit` on a Next.js repo whose route types are generated, so it records errors that CI never sees.
Shows up as: The build opens with a baseline of type errors on a main branch whose CI typecheck is green.
Instead: Run the project's own typecheck command (here `next typegen` first) before taking the baseline.
Source: wrap:2026-12-11
Status: checked

### F67
Name: Spec files that are not named SPEC.md count as source
Trap: The size count leaves out only files named SPEC.md, so specs kept under another name (docs/specs/<slug>.md) count toward the cap.
Shows up as: A 119-line PR reads as 616 and fails G9.
Instead: Land the spec files in their own PR first and stack the build on it, or get the owner's G9 exception before the build.
Source: wrap:2026-12-11 finding 3
Status: checked

### F69
Name: Pushing to a merged stack base
Trap: In a stack of PRs, the session keeps committing to a base branch whose PR has merged while the build ran.
Shows up as: New spec or fix commits sit on a branch nobody will merge again, and the next PR targets a dead base.
Instead: Fetch before any push. Put commits that are not on main yet on a fresh branch off main with its own PR, and merge main into the open build branch, with no rebase and no force push.
Source: wrap:2026-12-11
Status: checked

### F95
Name: The host page's window inside an editor canvas
Trap: A component drawn inside an editor canvas iframe reads the global `window` or `document`, which belong to the host page and not to the canvas.
Shows up as: A press that scrolls, measures or matches a media query does nothing in the canvas and works on the public page. A "Back to top" button left the canvas where it was.
Instead: Read the window and the document from the component's own element (`element.ownerDocument.defaultView`), and test the press inside the canvas.
Source: wrap:2026-12-18 (my generalisation)
Status: checked

### F109
Name: A new API route that only fails in the running app
Trap: A build adds an API route, and its tests and the production build pass.
Shows up as: The route answers 500 in the running app, because the running server never picked it up or the signed-in path differs from the tested one.
Instead: After adding a route, call it once in the running app, signed in, and expect to restart the dev server first.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F115
Name: A dev server started with real keys for a hand check
Trap: Claude starts a dev server to run a hand check, and copies `.env.local` in so it works.
Shows up as: The check runs against the real model and the real keys, which costs money and can leak, and nobody can tell from the screen.
Instead: Start it in mock mode, never copy `.env.local`, and confirm the first answer says `model: mock` before going on.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F130
Name: A library menu that differs between server and browser
Trap: A component library prints a closed menu or dialog in the server's HTML, and the browser leaves it out.
Shows up as: React throws the page away and draws it again on every load, with errors only the console shows.
Instead: Draw the menu only while it is open, read the running app's console on each new page, and test that the server's HTML has no menu in it.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F138
Name: Hidden text read as if it counted
Trap: A file a person hands over is turned into plain text for a model or a search.
Shows up as: Struck-out, commented or hidden words come out like any others, and an old or planted rule is quoted as a real one.
Instead: Leave out what a reader can't see (deleted text, `hidden`, `display: none`), and test with a file that has each.
Source: wrap:2026-12-24 (my generalisation)
Status: approved

### F141
Name: A lock on the page, not on its copies
Trap: A page is closed by a gate that knows its address, and the framework keeps the same page at other addresses for its own use (Next.js: `.rsc` and `.segments/`).
Shows up as: The page answers "locked" in a browser and in every test, and its copy still answers with all the words. The addresses differ between a laptop and the real host, so a local test can't see it.
Instead: List what the build made and ask the deployed preview for each one, signed out. A gate names the kinds of file it lets through, never "anything with an extension".
Source: wrap:2026-12-25 (my generalisation)
Status: approved

### F152
Name: A new address the lock doesn't know
Trap: A build serves files from a new address, after the site's lock was made.
Shows up as: The site says it is locked, and the new address still answers. F141 is about copies the framework makes. This one is an address a later build adds.
Instead: The SPEC says what each new address answers while the site is locked, with a test that asks for it signed out.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F155
Name: A link switch with no value
Trap: A page reads a switch with no value from its address, such as `?password`.
Shows up as: It works on a laptop and in every test. On Vercel the switch is dropped when a proxy rewrites the request, so the link does nothing (portfolio PR 310).
Instead: Give every switch a value (`?password=1`), and press the link on the deployed preview before anyone is asked to look.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F160
Name: A preview that publishes to the live site
Trap: A CMS runs on a pull request's preview and publishes to the main branch. The preview's editor knows a field that main's code doesn't.
Shows up as: The publish says it worked, then every deploy of main fails on the unknown field until the pull request merges (portfolio, 35 minutes on Dec 28).
Instead: On a preview, save drafts and refuse to publish, in words that say where to do it. Add a test that publishes from a preview and expects the refusal.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F162
Name: A limit set from the wrong measure
Trap: A limit counts what is easy to count, not what runs out on the server: its temp folder, its memory or its time.
Shows up as: A harmless file is refused and one the server can't finish gets in. A cap on a GIF's play time refused a 202 frame recording, and two of five others filled the temp folder. The error then blamed sign-in (portfolio PRs 301 and 325).
Instead: Name what runs out and set the limit from it. Test one file at the limit, on the real server where you can. The Critic measures there too. An error names a cause only when the code knows it.
Source: wrap:2026-12-29 (my generalisation)
Status: approved

### F167
Name: A redirect that outlives its page
Trap: A permanent redirect points to a page that was removed or never built.
Shows up as: An old link from another site ends in a 404 (portfolio PR 388).
Instead: When a page leaves the site, search the redirects for its address. Test that every redirect ends on a page that opens.
Source: wrap:2027-01-02 (my generalisation)
Status: approved
