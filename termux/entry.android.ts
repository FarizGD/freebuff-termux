// Android/Bionic entry point. Set Freebuff production configuration before
// importing the CLI. Both the browser login flow and authenticated API calls
// use the upstream split: codebuff.com for authenticated API requests and freebuff.com for browser login.
const defaults: Record<string, string> = {
  NEXT_PUBLIC_CB_ENVIRONMENT: "prod",
  NEXT_PUBLIC_CODEBUFF_APP_URL: "https://codebuff.com",
  NEXT_PUBLIC_FREEBUFF_APP_URL: "https://freebuff.com",
  NEXT_PUBLIC_SUPPORT_EMAIL: "support@freebuff.com",
  NEXT_PUBLIC_POSTHOG_API_KEY: "ci-not-a-key",
  NEXT_PUBLIC_POSTHOG_HOST_URL: "https://us.i.posthog.com",
  NEXT_PUBLIC_STRIPE_PUBLISHABLE_KEY: "ci-not-a-key",
  NEXT_PUBLIC_STRIPE_CUSTOMER_PORTAL: "https://billing.stripe.com/p/login/test",
  NEXT_PUBLIC_WEB_PORT: "3000",
}

for (const [key, value] of Object.entries(defaults)) {
  if (process.env[key] === undefined || process.env[key] === "") {
    process.env[key] = value
  }
}

await import("../cli/src/entry.ts")
