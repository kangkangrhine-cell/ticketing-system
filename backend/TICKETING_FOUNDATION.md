# Ticketing foundation (feature branch)

This branch adds a first backend foundation for the customer ticketing flow while preserving the existing event, course, and admin endpoints.

## New migration
Apply `backend/migrations/002_ticketing_foundation.sql` after the existing `001_init.sql`.

For an existing Docker Compose database, run from the backend directory:

```bash
docker compose exec -T db psql -U rhine -d rhine_ticketing < migrations/002_ticketing_foundation.sql
```

Do not reset the database or delete the existing volume.

## New API routes
- `GET /api/ticketing/events/:id/ticket-types`
- `GET /api/ticketing/events/:id/seats`
- `POST /api/ticketing/orders` (customer bearer token required)
- `GET /api/ticketing/orders` (customer bearer token required)
- `POST /api/auth/sms/send`
- `POST /api/auth/sms/verify`

The SMS send route intentionally returns HTTP 503 until a real SMS provider adapter is configured. It does not generate or expose fake verification codes. The verification route is prepared for hashed, expiring, single-use codes, but code delivery/provider integration is still required.

## Important implementation boundary
- Existing admin and course APIs are unchanged.
- Ticket types and seat rows need admin management endpoints/UI before production use.
- The physical seat layout is intentionally not seeded; import it only after the venue seating plan is supplied.
- Payment creation, signed WeChat notifications, order-expiry release worker, refunds, and ticket QR issuance are not implemented yet.
- Do not accept real money or advertise real tickets as available until those parts and end-to-end concurrency tests are complete.
