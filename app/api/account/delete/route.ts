import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { NextResponse } from "next/server";

import { getSupabaseConfig, isSupabaseConfigured } from "@/lib/supabase/config";

export const runtime = "nodejs";

interface AccountDeletionResult {
  clearedLocal: boolean;
  remoteDeleted: string[];
  remoteErrors: string[];
  authDeleted: boolean;
}

type AdminClient = SupabaseClient;

const USER_DELETE_TARGETS = [
  ["audio_reactions", "user_id"],
  ["audio_comments", "user_id"],
  ["audio_posts", "user_id"],
  ["follows", "follower_id"],
  ["follows", "following_id"],
  ["account_memberships", "user_id"],
  ["match_queue", "user_id"],
  ["map_presence", "user_id"],
  ["session_decisions", "user_id"],
  ["community_posts", "user_id"],
  ["jam_streaks", "user_id"],
  ["vault_items", "user_id"],
  ["project_applications", "applicant_id"],
  ["project_needs", "author_id"],
  ["circle_members", "user_id"],
  ["circle_posts", "author_id"],
  ["listening_room_reactions", "user_id"],
  ["listening_rooms", "creator_id"],
  ["listening_rooms", "host_user_id"],
  ["music_projects", "owner_id"],
  ["collab_workspaces", "owner_id"],
  ["circles", "owner_id"],
  ["content_reports", "reporter_id"],
  ["user_profiles", "user_id"],
] as const;

function serviceRoleKey(): string | null {
  return process.env.SUPABASE_SERVICE_ROLE_KEY ?? null;
}

function publicObjectPath(fileUrl: string, bucket: string): string | null {
  const marker = `/object/public/${bucket}/`;
  const idx = fileUrl.indexOf(marker);
  if (idx === -1) return null;
  return fileUrl.slice(idx + marker.length);
}

function supabaseClient(key: string): SupabaseClient {
  const { url } = getSupabaseConfig();
  return createClient(url, key, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  });
}

async function authenticatedUserId(request: Request): Promise<string | null> {
  const header = request.headers.get("authorization") ?? "";
  const [scheme, token] = header.split(" ");
  if (scheme !== "Bearer" || !token || !isSupabaseConfigured()) return null;

  const { anonKey } = getSupabaseConfig();
  const verifier = supabaseClient(anonKey);
  const { data, error } = await verifier.auth.getUser(token);
  if (error || !data.user) return null;
  return data.user.id;
}

async function deleteWhere(
  admin: AdminClient,
  table: string,
  column: string,
  userId: string,
  remoteDeleted: string[],
  remoteErrors: string[]
) {
  const { error } = await admin.from(table).delete().eq(column, userId);
  if (error) {
    remoteErrors.push(`${table}.${column}: ${error.message}`);
  } else {
    remoteDeleted.push(`${table}.${column}`);
  }
}

async function deleteOwnedStorage(
  admin: AdminClient,
  userId: string,
  remoteDeleted: string[],
  remoteErrors: string[]
) {
  const { data: vaultItems, error: vaultError } = await admin
    .from("vault_items")
    .select("file_url")
    .eq("user_id", userId);

  if (vaultError) {
    remoteErrors.push(`vault_items.file_url: ${vaultError.message}`);
  } else {
    const paths = (vaultItems ?? [])
      .map((item) => publicObjectPath(item.file_url ?? "", "vault"))
      .filter((path): path is string => Boolean(path));
    if (paths.length > 0) {
      const { error } = await admin.storage.from("vault").remove(paths);
      if (error) remoteErrors.push(`vault storage: ${error.message}`);
      else remoteDeleted.push("vault storage");
    }
  }

  const { data: profile, error: profileError } = await admin
    .from("user_profiles")
    .select("cover_image_url")
    .eq("user_id", userId)
    .maybeSingle();

  if (profileError) {
    remoteErrors.push(`user_profiles.cover_image_url: ${profileError.message}`);
    return;
  }

  const coverPath = publicObjectPath(profile?.cover_image_url ?? "", "covers");
  if (coverPath) {
    const { error } = await admin.storage.from("covers").remove([coverPath]);
    if (error) remoteErrors.push(`covers storage: ${error.message}`);
    else remoteDeleted.push("covers storage");
  }
}

export async function POST(request: Request) {
  if (!isSupabaseConfigured()) {
    return NextResponse.json({ error: "Supabase is not configured." }, { status: 503 });
  }

  const key = serviceRoleKey();
  if (!key) {
    return NextResponse.json(
      { error: "Account deletion requires SUPABASE_SERVICE_ROLE_KEY on the server." },
      { status: 501 }
    );
  }

  const userId = await authenticatedUserId(request);
  if (!userId) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  const admin = supabaseClient(key);
  const remoteDeleted: string[] = [];
  const remoteErrors: string[] = [];

  await deleteOwnedStorage(admin, userId, remoteDeleted, remoteErrors);

  if (remoteErrors.length > 0) {
    return NextResponse.json(
      {
        error: "Account deletion did not complete.",
        clearedLocal: false,
        remoteDeleted,
        remoteErrors,
        authDeleted: false,
      } satisfies AccountDeletionResult & { error: string },
      { status: 500 }
    );
  }

  for (const [table, column] of USER_DELETE_TARGETS) {
    await deleteWhere(admin, table, column, userId, remoteDeleted, remoteErrors);
  }

  if (remoteErrors.length > 0) {
    return NextResponse.json(
      {
        error: "Account deletion did not complete.",
        clearedLocal: false,
        remoteDeleted,
        remoteErrors,
        authDeleted: false,
      } satisfies AccountDeletionResult & { error: string },
      { status: 500 }
    );
  }

  const { error } = await admin.auth.admin.deleteUser(userId);
  if (error) {
    return NextResponse.json(
      {
        error: `Auth user deletion failed: ${error.message}`,
        clearedLocal: false,
        remoteDeleted,
        remoteErrors: [`auth.users: ${error.message}`],
        authDeleted: false,
      } satisfies AccountDeletionResult & { error: string },
      { status: 500 }
    );
  }

  return NextResponse.json({
    clearedLocal: true,
    remoteDeleted,
    remoteErrors,
    authDeleted: true,
  } satisfies AccountDeletionResult);
}
