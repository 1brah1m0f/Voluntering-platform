import type { SupabaseClient } from "npm:@supabase/supabase-js@2.117.3";

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
  "Cache-Control": "no-store",
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers });

/** Deletes the account of the person who asks, and never anyone else's: the id comes only from their own session. */
export function createHandler(deps: { userClient: (auth: string) => SupabaseClient; adminClient: () => SupabaseClient }) {
  return async (req: Request): Promise<Response> => {
    try {
      if (req.method === "OPTIONS") return new Response("ok", { headers });
      if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
      const { data } = await deps.userClient(req.headers.get("Authorization") ?? "").auth.getUser();
      const user = data?.user;
      if (!user) return json({ error: "unauthorized" }, 401);
      const body = await req.json().catch(() => null);
      if (body?.action !== "delete" || body?.confirm !== true) return json({ error: "bad_request" }, 400);

      const admin = deps.adminClient();
      const { data: profile, error: profileError } = await admin.from("profiles").select("is_admin").eq("id", user.id).maybeSingle();
      if (profileError) throw profileError;
      // The site could be left without anyone to run it.
      if (profile?.is_admin) return json({ error: "admin_account" }, 403);

      // Files are not rows of the account, so they are removed first. Everything else goes with
      // the account: every table refers to it with "on delete cascade".
      const photos = admin.storage.from("avatars");
      const { data: files, error: listError } = await photos.list(user.id, { limit: 1000 });
      if (listError) throw listError;
      if (files?.length) {
        const { error } = await photos.remove(files.map((f) => `${user.id}/${f.name}`));
        if (error) throw error;
      }
      const { error } = await admin.auth.admin.deleteUser(user.id);
      if (error) throw error;
      return json({ deleted: true });
    } catch (err) {
      console.error("account: not deleted", err instanceof Error ? err.message : err);
      return json({ error: "server_error" }, 500);
    }
  };
}
