# ⚡ Flash Sale System — Space-Based Architecture

## Kiến trúc tổng quan

```
┌──────────────────────────────────────────────────────────────┐
│                      FRONTEND (React)                        │
│                      Port: 5173/3000                         │
└─────────────────────────┬────────────────────────────────────┘
                          │
              ┌───────────▼───────────┐
              │     API GATEWAY       │
              │      Port: 8080       │
              │  (Rate Limit, Route)  │
              └──┬──────┬──────┬───┬──┘
                 │      │      │   │
  ┌──────────────▼┐ ┌───▼────┐ ┌▼───────┐ ┌──▼───────────┐
  │ PU1 Product   │ │PU2 Cart│ │PU3     │ │ PU4          │
  │ :8081         │ │ :8082  │ │Order   │ │ Inventory    │
  │ /api/products │ │/api/   │ │:8083   │ │ :8084        │
  └───────┬───────┘ └───┬────┘ └───┬────┘ └──────┬───────┘
          │             │          │              │
          ▼             ▼          ▼              ▼
  ┌────────────────────────────────────────────────────────────┐
  │               REDIS - DATA GRID (Memory)                   │
  │                     Port: 6379                              │
  │  ┌─────────┐  ┌──────┐  ┌────────┐  ┌───────────────┐     │
  │  │Products │  │Carts │  │Orders  │  │ Stock Levels  │     │
  │  └─────────┘  └──────┘  └────────┘  └───────────────┘     │
  └──────────────────────────┬─────────────────────────────────┘
                             │
                    Async Write-Behind
                      (đồng bộ nền)
                             │
                             ▼
  ┌────────────────────────────────────────────────────────────┐
  │                   DATABASE (MySQL/PostgreSQL)               │
  │                     Port: 3306/5432                         │
  │  ┌─────────┐  ┌──────┐  ┌────────┐  ┌───────────────┐     │
  │  │products │  │carts │  │orders  │  │  inventory    │     │
  │  └─────────┘  └──────┘  └────────┘  └───────────────┘     │
  └────────────────────────────────────────────────────────────┘
       ⚠️ PU KHÔNG đọc DB trực tiếp — chỉ đọc/ghi qua Data Grid
```

## Nguyên lý Space-Based Architecture

- **Hạn chế DB** → tránh bottleneck
- **Dữ liệu nằm trong Memory Grid** (Redis = Data Grid)
- **Xử lý tại Processing Unit (PU)** = Service + cache local
- **Không gọi DB trực tiếp** ở bất kỳ PU nào

## Cài đặt & Chạy

### 1. Cài Redis
```bash
# Windows: download Redis từ https://github.com/microsoftarchive/redis/releases
# Hoặc dùng Docker:
docker run -d -p 6379:6379 --name redis redis:alpine
```

### 2. Cài dependencies
```bash
npm install                    # Root (seed script)
cd pu1-product && npm install  # PU1
cd ../pu2-cart && npm install  # PU2
cd ../pu3-order && npm install # PU3
cd ../pu4-inventory && npm install # PU4
cd ../frontend && npm install  # Frontend
```

### 3. Chạy toàn bộ
```bash
# Cách 1: Dùng script
start-all.bat

# Cách 2: Chạy từng service
node seed-redis.js              # Seed data vào Redis
cd pu1-product && node index.js # PU1: port 8081
cd pu2-cart && node index.js    # PU2: port 8082
cd pu3-order && node index.js   # PU3: port 8083
cd pu4-inventory && node index.js # PU4: port 8084
cd frontend && npm run dev      # Frontend: port 5173
```

## K6 Load Testing (Bonus)

### Cài K6
```bash
# Windows (Winget):
winget install grafana.k6

# Hoặc Chocolatey:
choco install k6
```

### Chạy test
```bash
# Test 1: Load Test (ramp up 200 users)
k6 run k6-tests/load-test.js

# Test 2: Stress Test (500 concurrent users)
k6 run k6-tests/stress-test.js

# Test 3: Spike Test (đột ngột 500 users - mô phỏng Flash Sale mở bán)
k6 run k6-tests/spike-test.js
```

### Các kịch bản test
| Test | Mô tả | Peak Users |
|---|---|---|
| `load-test.js` | Ramp-up từ từ, full flow | 200 VUs |
| `stress-test.js` | Đẩy tải cực cao | 500 VUs |
| `spike-test.js` | Spike đột ngột (như Flash Sale) | 500 VUs |

### Metrics quan trọng
- **http_req_duration p(95)** — 95% request phải < 500ms
- **http_req_failed** — Tỉ lệ lỗi < 5%
- **checkout_success / checkout_fail** — Tỉ lệ đặt hàng thành công

---

## API Endpoints

| PU | Endpoint | Method | Mô tả |
|---|---|---|---|
| PU1 | `/products` | GET | Danh sách sản phẩm |
| PU1 | `/products/:id` | GET | Chi tiết sản phẩm |
| PU2 | `/cart/add` | POST | Thêm vào giỏ hàng |
| PU2 | `/cart?userId=xxx` | GET | Xem giỏ hàng |
| PU3 | `/checkout` | POST | Đặt hàng |
| PU3 | `/orders?userId=xxx` | GET | Xem đơn hàng |
| PU4 | `/stock/:productId` | GET | Xem tồn kho |
| PU4 | `/stock` | GET | Toàn bộ tồn kho |

## Luồng xử lý chính

1. User xem sản phẩm → **PU1** đọc từ Redis
2. User thêm vào giỏ → **PU2** lưu vào Redis
3. User checkout → **PU3** lấy cart từ Redis → giảm stock trên Redis → tạo order trên Redis
4. Stock giảm ngay lập tức (real-time) trên Redis
5. **KHÔNG chờ DB** ở bất kỳ bước nào

## Phân công

| Người | Vai trò | Thư mục |
|---|---|---|
| 1 | Frontend (React) | `frontend/` |
| 2 | PU1 - Product | `pu1-product/` |
| 3 | PU2 - Cart | `pu2-cart/` |
| 4 | PU3 - Order | `pu3-order/` |
| 5 | PU4 - Inventory | `pu4-inventory/` |
