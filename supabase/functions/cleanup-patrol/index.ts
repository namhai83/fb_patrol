import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface CleanupRequestBody {
  patrol_id: string;
  technician_id?: string;
  internal_ingest_id?: string;
  server_report_code?: string | null;
  verified_gps_count: number;
  verified_photo_count: number;
  verified_at?: string;
}

const STORAGE_BUCKET = "patrol-photos";

function constantTimeEquals(a: string, b: string): boolean {
  const encoder = new TextEncoder();
  const bytesA = encoder.encode(a);
  const bytesB = encoder.encode(b);
  const maxLen = Math.max(bytesA.length, bytesB.length);
  let diff = bytesA.length ^ bytesB.length;
  for (let i = 0; i < maxLen; i++) {
    const ba = i < bytesA.length ? bytesA[i] : 0;
    const bb = i < bytesB.length ? bytesB[i] : 0;
    diff |= ba ^ bb;
  }
  return diff === 0;
}

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") {
    return jsonResponse(
      {
        success: false,
        error_code: "METHOD_NOT_ALLOWED",
        message: "Chỉ hỗ trợ phương thức POST.",
      },
      405,
    );
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const expectedCleanupSecret =
    Deno.env.get("CLEANUP_WEBHOOK_SHARED_SECRET") ?? "";

  if (!supabaseUrl || !serviceRoleKey || !expectedCleanupSecret) {
    return jsonResponse(
      {
        success: false,
        error_code: "SERVER_MISCONFIGURED",
        message: "Thiếu cấu hình biến môi trường Supabase hoặc Cleanup Secret.",
      },
      500,
    );
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const expectedAuth = `Bearer ${serviceRoleKey}`;
  const cleanupSecret = req.headers.get("X-Cleanup-Secret") ?? "";

  if (
    !authHeader ||
    !constantTimeEquals(authHeader, expectedAuth) ||
    !cleanupSecret ||
    !constantTimeEquals(cleanupSecret, expectedCleanupSecret)
  ) {
    return jsonResponse(
      {
        success: false,
        error_code: "UNAUTHORIZED",
        message: "Xác thực service_role hoặc X-Cleanup-Secret không hợp lệ.",
      },
      401,
    );
  }

  let payload: CleanupRequestBody;
  try {
    payload = (await req.json()) as CleanupRequestBody;
  } catch {
    return jsonResponse(
      {
        success: false,
        error_code: "INVALID_JSON",
        message: "Thân request JSON không hợp lệ.",
      },
      400,
    );
  }

  if (
    !payload ||
    typeof payload.patrol_id !== "string" ||
    payload.patrol_id.trim() === "" ||
    typeof payload.verified_gps_count !== "number" ||
    typeof payload.verified_photo_count !== "number"
  ) {
    return jsonResponse(
      {
        success: false,
        error_code: "BAD_REQUEST",
        message:
          "Thiếu patrol_id, verified_gps_count hoặc verified_photo_count.",
      },
      400,
    );
  }

  const patrolId = payload.patrol_id.trim();
  const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // 1. Kiểm tra tồn tại & trạng thái 'completed' của phiên tuần tra
  const { data: session, error: sessionErr } = await supabaseAdmin
    .from("patrol_sessions")
    .select("id, technician_id, status")
    .eq("id", patrolId)
    .maybeSingle();

  if (sessionErr) {
    return jsonResponse(
      {
        success: false,
        error_code: "DB_QUERY_FAILED",
        message: sessionErr.message,
      },
      500,
    );
  }

  if (!session) {
    return jsonResponse(
      {
        success: false,
        error_code: "PATROL_NOT_FOUND",
        message: `Không tìm thấy phiên tuần tra ${patrolId} trên Supabase Staging.`,
      },
      404,
    );
  }

  if (session.status !== "completed") {
    return jsonResponse(
      {
        success: false,
        error_code: "PATROL_NOT_COMPLETED",
        message: `Phiên tuần tra đang ở trạng thái '${session.status}', chưa thể xóa dữ liệu đệm.`,
      },
      409,
    );
  }

  if (
    payload.technician_id &&
    payload.technician_id !== session.technician_id
  ) {
    return jsonResponse(
      {
        success: false,
        error_code: "TECHNICIAN_MISMATCH",
        message: "technician_id không khớp với phiên tuần tra trên Staging.",
      },
      409,
    );
  }

  // 2. Đếm gps_points, patrol_photos, patrol_reports trên Staging
  const { count: gpsCount, error: gpsCountErr } = await supabaseAdmin
    .from("gps_points")
    .select("id", { count: "exact", head: true })
    .eq("patrol_id", patrolId);

  if (gpsCountErr) {
    return jsonResponse(
      {
        success: false,
        error_code: "DB_QUERY_FAILED",
        message: gpsCountErr.message,
      },
      500,
    );
  }

  const { data: photoRows, count: photoCount, error: photoErr } =
    await supabaseAdmin
      .from("patrol_photos")
      .select("id, remote_storage_path", { count: "exact" })
      .eq("patrol_id", patrolId);

  if (photoErr) {
    return jsonResponse(
      {
        success: false,
        error_code: "DB_QUERY_FAILED",
        message: photoErr.message,
      },
      500,
    );
  }

  const { count: reportCount, error: reportErr } = await supabaseAdmin
    .from("patrol_reports")
    .select("id", { count: "exact", head: true })
    .eq("patrol_id", patrolId);

  if (reportErr) {
    return jsonResponse(
      {
        success: false,
        error_code: "DB_QUERY_FAILED",
        message: reportErr.message,
      },
      500,
    );
  }

  const stagingGpsCount = gpsCount ?? 0;
  const stagingPhotoCount = photoCount ?? 0;
  const stagingReportCount = reportCount ?? 0;

  if (
    stagingGpsCount !== payload.verified_gps_count ||
    stagingPhotoCount !== payload.verified_photo_count
  ) {
    return jsonResponse(
      {
        success: false,
        error_code: "COUNT_MISMATCH",
        message:
          "Số lượng bản ghi trên Supabase Staging không khớp với số lượng Server nội bộ xác nhận; hủy thao tác xóa.",
        staging_counts: { gps: stagingGpsCount, photos: stagingPhotoCount },
        verified_counts: {
          gps: payload.verified_gps_count,
          photos: payload.verified_photo_count,
        },
      },
      409,
    );
  }

  // 3. BẮT BUỘC XÓA STORAGE OBJECTS TRƯỚC (tránh orphan objects khi CASCADE)
  const pathSet = new Set<string>();
  for (const row of photoRows ?? []) {
    if (
      typeof row.remote_storage_path === "string" &&
      row.remote_storage_path.trim().length > 0
    ) {
      pathSet.add(row.remote_storage_path.trim());
    }
  }

  const folderPrefix = `${session.technician_id}/${patrolId}`;
  const { data: listedFiles, error: listErr } = await supabaseAdmin.storage
    .from(STORAGE_BUCKET)
    .list(folderPrefix, { limit: 1000 });

  if (listErr) {
    return jsonResponse(
      {
        success: false,
        error_code: "STORAGE_LIST_FAILED",
        message: `Không thể liệt kê tệp Storage trước khi xóa: ${listErr.message}`,
      },
      502,
    );
  }

  for (const item of listedFiles ?? []) {
    if (item.name) {
      pathSet.add(`${folderPrefix}/${item.name}`);
    }
  }

  const pathsToDelete = Array.from(pathSet);
  let deletedStorageObjects = 0;

  if (pathsToDelete.length > 0) {
    const { data: removed, error: removeErr } = await supabaseAdmin.storage
      .from(STORAGE_BUCKET)
      .remove(pathsToDelete);

    if (removeErr) {
      return jsonResponse(
        {
          success: false,
          error_code: "STORAGE_DELETE_FAILED",
          message: `Xóa Storage thất bại (${removeErr.message}); đã hủy xóa PostgreSQL để tránh orphan objects.`,
        },
        502,
      );
    }

    deletedStorageObjects = removed?.length ?? pathsToDelete.length;
  }

  // 4. XÓA POSTGRESQL SAU (ON DELETE CASCADE dọn gps_points, patrol_photos, patrol_reports)
  const { error: deleteErr } = await supabaseAdmin
    .from("patrol_sessions")
    .delete()
    .eq("id", patrolId);

  if (deleteErr) {
    return jsonResponse(
      {
        success: false,
        error_code: "DB_DELETE_FAILED",
        message: `Đã xóa Storage nhưng xóa PostgreSQL thất bại: ${deleteErr.message}`,
      },
      502,
    );
  }

  return jsonResponse(
    {
      success: true,
      patrol_id: patrolId,
      server_report_code: payload.server_report_code ?? null,
      deleted_storage_objects: deletedStorageObjects,
      deleted_gps_count: stagingGpsCount,
      deleted_photo_count: stagingPhotoCount,
      deleted_report_count: stagingReportCount,
      cleaned_at: new Date().toISOString(),
    },
    200,
  );
});
