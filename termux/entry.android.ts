// Android/Bionic entry point. Set Freebuff production configuration before
// importing the CLI. Login happens on freebuff.com, and bearer-token API calls
// must be sent to the same first-party service, not the legacy codebuff.com host.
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
