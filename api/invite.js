// Lets a signed-in editor invite a family member by email.
// Needs two Vercel environment variables: SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY.
const { createClient } = require("@supabase/supabase-js");

module.exports = async (req, res) => {
  if (req.method !== "POST") return res.status(405).json({ error: "Use POST." });
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    return res.status(500).json({ error: "Invites aren’t set up yet. Add SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in Vercel, then redeploy." });
  }
  const admin = createClient(url, key, { auth: { persistSession: false } });

  const token = (req.headers.authorization || "").replace(/^Bearer /, "");
  const { data: u, error: ue } = await admin.auth.getUser(token);
  if (ue || !u || !u.user) return res.status(401).json({ error: "Please sign in again." });

  const { data: m } = await admin.from("members").select("role").eq("user_id", u.user.id).maybeSingle();
  if (!m || m.role !== "editor") return res.status(403).json({ error: "Only editors can invite people." });

  const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {});
  const email = String(body.email || "").trim().toLowerCase();
  const role = body.role === "editor" ? "editor" : "viewer";
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return res.status(400).json({ error: "That doesn’t look like an email address." });

  const origin = req.headers.origin || `https://${req.headers.host}`;
  const { data, error } = await admin.auth.admin.inviteUserByEmail(email, { redirectTo: origin });
  if (error) return res.status(400).json({ error: error.message });

  await admin.from("members").upsert({ user_id: data.user.id, role });
  return res.status(200).json({ ok: true });
};
