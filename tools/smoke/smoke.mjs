import {chromium} from "playwright";

const baseUrl = process.argv[2] ?? process.env.SMOKE_BASE_URL;
const titlePrefix = process.env.SMOKE_TITLE_PREFIX ?? "Team Notes";
const signInHeading = process.env.SMOKE_SIGN_IN_HEADING ?? "Sign in";
const timeoutMs = Number(process.env.SMOKE_TIMEOUT_MS ?? 60000);

function fail(message, details = []) {
  console.error(`SMOKE FAIL: ${message}`);
  for (const line of details) console.error(`  ${line}`);
  process.exitCode = 1;
}

function firstLine(error) {
  return String(error?.message ?? error).split("\n")[0];
}

function parseBaseUrl(value) {
  if (!value) return null;
  try {
    const url = new URL(value);
    return url.protocol === "http:" || url.protocol === "https:" ? url : null;
  } catch {
    return null;
  }
}

async function run(url) {
  const browserErrors = [];
  const browser = await chromium.launch();
  try {
    const context = await browser.newContext({
      locale: "en-US",
      viewport: {width: 1280, height: 800},
    });
    const page = await context.newPage();
    page.on("pageerror", (error) => browserErrors.push(`pageerror: ${error.message}`));
    page.on("console", (message) => {
      if (message.type() === "error") browserErrors.push(`console: ${message.text()}`);
    });

    console.log(`Opening ${url.href}`);
    let response;
    try {
      response = await page.goto(url.href, {
        waitUntil: "load",
        timeout: timeoutMs,
      });
    } catch (error) {
      return fail(`could not load ${url.href}.`, [firstLine(error)]);
    }
    if (response && !response.ok()) return fail(`${url.href} answered HTTP ${response.status()}.`);

    try {
      await page.locator("flutter-view, flt-glass-pane").first().waitFor({state: "attached", timeout: timeoutMs});
    } catch {
      return fail(`Flutter did not boot within ${timeoutMs} ms (no flutter-view or flt-glass-pane).`, browserErrors);
    }
    console.log("Flutter booted.");

    // Flutter web builds its accessibility tree only after this 1px off-screen button is clicked.
    try {
      const placeholder = page.locator("flt-semantics-placeholder");
      await placeholder.waitFor({state: "attached", timeout: timeoutMs});
      await placeholder.dispatchEvent("click");
    } catch (error) {
      return fail("could not enable the accessibility tree (flt-semantics-placeholder).", [firstLine(error), ...browserErrors]);
    }

    try {
      await page.getByRole("heading", {name: signInHeading}).first().waitFor({state: "attached", timeout: timeoutMs});
    } catch {
      return fail(`the sign-in heading "${signInHeading}" did not appear in the accessibility tree.`, browserErrors);
    }
    console.log(`Sign-in heading "${signInHeading}" found.`);

    const title = await page.title();
    if (!title.startsWith(titlePrefix)) return fail(`page title is "${title}", expected it to start with "${titlePrefix}".`);
    console.log(`Page title "${title}" OK.`);
    console.log("SMOKE OK");
  } finally {
    await browser.close();
  }
}

const url = parseBaseUrl(baseUrl);
if (!url) {
  fail("pass the base URL (http or https) as the first argument or in SMOKE_BASE_URL.");
} else {
  await run(url).catch((error) => fail("unexpected error.", [String(error?.stack ?? error)]));
}
