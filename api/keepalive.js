// Runs once a day (see vercel.json) so Supabase never sees the project as idle.
module.exports = async (req, res) => {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) return res.status(500).json({ ok: false, error: "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY" });
  try {
    const r = await fetch(url + "/rest/v1/members?select=user_id&limit=1", {
      headers: { apikey: key, Authorization: "Bearer " + key }
    });
    return res.status(r.ok ? 200 : 502).json({ ok: r.ok });
  } catch (e) {
    return res.status(502).json({ ok: false });
  }
};
