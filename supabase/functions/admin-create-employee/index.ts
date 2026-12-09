import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function errorResponse(code: string, message: string, status = 400) {
  return jsonResponse({ success: false, data: null, error: { code, message } }, status);
}

const VALID_ROLES = new Set(["super_admin", "hr_admin", "supervisor", "employee"]);

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return errorResponse("METHOD_NOT_ALLOWED", "Only POST is allowed.", 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

  if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceKey) {
    return errorResponse("SERVER_CONFIG_ERROR", "Missing Supabase environment configuration.", 500);
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return errorResponse("UNAUTHORIZED", "Missing Authorization header.", 401);
  }

  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });

  const {
    data: { user: caller },
    error: authError,
  } = await userClient.auth.getUser();

  if (authError || !caller) {
    return errorResponse("UNAUTHORIZED", "Invalid or expired session.", 401);
  }

  const adminClient = createClient(supabaseUrl, supabaseServiceKey);

  const { data: callerProfile, error: callerProfileError } = await adminClient
    .from("profiles")
    .select("id, company_id, role, is_active")
    .eq("id", caller.id)
    .single();

  if (callerProfileError || !callerProfile || !callerProfile.is_active) {
    return errorResponse("FORBIDDEN", "Active employee profile not found.", 403);
  }

  if (!["super_admin", "hr_admin"].includes(callerProfile.role)) {
    return errorResponse("FORBIDDEN", "Insufficient permissions to create employees.", 403);
  }

  let payload: Record<string, unknown>;
  try {
    payload = await req.json();
  } catch {
    return errorResponse("INVALID_JSON", "Request body must be valid JSON.", 400);
  }

  const email = typeof payload.email === "string" ? payload.email.trim().toLowerCase() : "";
  const password = typeof payload.password === "string" ? payload.password : "";
  const fullName = typeof payload.full_name === "string" ? payload.full_name.trim() : "";
  const employeeCode = typeof payload.employee_code === "string" ? payload.employee_code.trim() : "";
  const departmentId =
    typeof payload.department_id === "string" && payload.department_id.trim().length > 0
      ? payload.department_id.trim()
      : null;
  const role = typeof payload.role === "string" ? payload.role.trim() : "employee";
  const annualLeaveQuota =
    typeof payload.annual_leave_quota === "number" && payload.annual_leave_quota >= 0
      ? Math.floor(payload.annual_leave_quota)
      : 12;

  if (!email || !email.includes("@")) {
    return errorResponse("VALIDATION_ERROR", "Valid email is required.", 400);
  }
  if (password.length < 8) {
    return errorResponse("VALIDATION_ERROR", "Password must be at least 8 characters.", 400);
  }
  if (!fullName) {
    return errorResponse("VALIDATION_ERROR", "Full name is required.", 400);
  }
  if (!employeeCode) {
    return errorResponse("VALIDATION_ERROR", "Employee code is required.", 400);
  }
  if (!VALID_ROLES.has(role)) {
    return errorResponse("VALIDATION_ERROR", "Invalid role.", 400);
  }
  if (callerProfile.role === "hr_admin" && role === "super_admin") {
    return errorResponse("FORBIDDEN", "HR Admin cannot create a Super Admin.", 403);
  }

  const { data: createdAuth, error: createAuthError } =
    await adminClient.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
    });

  if (createAuthError || !createdAuth.user) {
    return errorResponse(
      "AUTH_CREATE_FAILED",
      createAuthError?.message ?? "Failed to create auth user.",
      400
    );
  }

  const newUserId = createdAuth.user.id;

  const { data: createdProfile, error: profileError } = await adminClient
    .from("profiles")
    .insert({
      id: newUserId,
      company_id: callerProfile.company_id,
      department_id: departmentId,
      employee_code: employeeCode,
      full_name: fullName,
      email,
      role,
      annual_leave_quota: annualLeaveQuota,
    })
    .select("*")
    .single();

  if (profileError) {
    await adminClient.auth.admin.deleteUser(newUserId);
    return errorResponse("PROFILE_CREATE_FAILED", profileError.message, 400);
  }

  await adminClient.from("audit_logs").insert({
    company_id: callerProfile.company_id,
    actor_id: caller.id,
    action: "create_employee",
    table_name: "profiles",
    record_id: newUserId,
    changes: {
      employee_code: employeeCode,
      email,
      role,
      department_id: departmentId,
    },
  });

  return jsonResponse({ success: true, data: createdProfile, error: null }, 201);
});
