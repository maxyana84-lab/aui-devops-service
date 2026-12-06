// Load test for the HPA (bonus 2).
// Ramps up to 100 virtual users hitting the HTTPS endpoint, holds, ramps down.
// Run:  k6 run -e APP_URL=https://app.<ip>.sslip.io loadtest/k6-load.js
//   or: kubectl apply -f loadtest/k6-job.yaml  (see the README)
import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE = __ENV.APP_URL;

export const options = {
  stages: [
    { duration: '1m', target: 50 },
    { duration: '4m', target: 100 },
    { duration: '1m', target: 0 },
  ],
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<800'],
  },
};

export default function () {
  const res = http.get(`${BASE}/`);
  check(res, { 'status 200': (r) => r.status === 200 });

  const created = http.post(`${BASE}/items`, JSON.stringify({ name: `item-${__VU}-${__ITER}` }),
    { headers: { 'Content-Type': 'application/json' } });
  check(created, { 'created 201': (r) => r.status === 201 });

  sleep(0.1);
}
