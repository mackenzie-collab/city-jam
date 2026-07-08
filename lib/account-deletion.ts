import { getSupabase } from "@/lib/supabase/client";
import { isSupabaseConfigured } from "@/lib/supabase/config";

export interface AccountDeletionResult {
  clearedLocal: boolean;
  remoteDeleted: string[];
  remoteErrors: string[];
  authDeleted?: boolean;
}

export function clearLocalUserData(userId: string): void {
  if (typeof window === "undefined") return;
  localStorage.removeItem("city-jam-auth");
  localStorage.removeItem("city-jam-user-id");
  localStorage.removeItem(`city-jam-streak:${userId}`);
  sessionStorage.removeItem("cj-map-hidden");
  sessionStorage.removeItem("cj-mic-consent");
  sessionStorage.removeItem("cj-geo-consent");
}

export async function deleteUserAccount(userId: string): Promise<AccountDeletionResult> {
  if (!isSupabaseConfigured()) {
    clearLocalUserData(userId);
    return {
      clearedLocal: true,
      remoteDeleted: [],
      remoteErrors: [],
      authDeleted: false,
    };
  }

  const supabase = getSupabase();
  if (!supabase) throw new Error("Supabase not configured");

  const { data, error } = await supabase.auth.getSession();
  if (error || !data.session?.access_token) {
    throw new Error("Sign in again before deleting your account.");
  }

  const response = await fetch("/api/account/delete", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${data.session.access_token}`,
    },
  });

  const payload = await response.json().catch(() => null);
  if (!response.ok) {
    const message =
      payload?.error ??
      "Account deletion failed. Your account has not been removed.";
    throw new Error(message);
  }

  clearLocalUserData(userId);

  return payload as AccountDeletionResult;
}
