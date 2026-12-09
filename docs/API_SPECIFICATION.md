# API Specification

Standard response envelope for all RPC / Edge Functions:

```json
{
  "success": true,
  "data": {},
  "error": null
}
```

Operations (`get_my_profile`, `get_my_schedule`, `check_in`, `check_out`, `submit_leave_request`, `submit_overtime_request`, `approve_request`, `reject_request`, `correct_attendance`, `generate_qr`, `validate_qr`, `register_device`, `revoke_device`) will be documented in detail as each phase is implemented.
