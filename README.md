# Family Tree

Plain HTML, CSS and JavaScript front end, Supabase for the database and logins, Vercel for hosting.

## Files
- `index.html` the whole app
- `config.js` your Supabase project URL and anon key (public values)
- `schema.sql` full database setup for a brand new project
- `upgrade.sql` adds the newer features to an existing project (run once)
- `api/invite.js` sends invitation emails (editors only)
- `api/keepalive.js` and `vercel.json` a daily ping so Supabase does not pause the project
- `package.json` tells Vercel which library the api files need

## Vercel settings (Project Settings > Environment Variables)
- `SUPABASE_URL` the same project URL as in config.js
- `SUPABASE_SERVICE_ROLE_KEY` the secret service_role key from Supabase. Keep it only here, never in config.js or on GitHub.
Redeploy after adding them.

## Supabase settings
- Authentication > URL Configuration: set Site URL to your Vercel address and add it under Redirect URLs.
- Authentication > sign-in settings: turn off public sign-ups.
