create table public.products (
  id text primary key,
  name text not null,
  description text not null,
  price_inr numeric(10, 2) not null check (price_inr > 0),
  emoji text not null,
  color text not null,
  tag text not null,
  sort_order integer not null,
  is_active boolean not null default true
);

insert into public.products (id, name, description, price_inr, emoji, color, tag, sort_order)
values
  ('mug', 'Sunday Ceramic Mug', 'Hand-finished stoneware · 12 oz', 28, '☕', '#eee3d7', 'BEST LOVED', 1),
  ('tote', 'Market Day Tote', 'Recycled cotton · made to carry more', 32, '👜', '#e7e9dc', 'EVERYDAY', 2),
  ('candle', 'Slow Morning Candle', 'Cedar + bergamot · 45-hour burn', 24, '🕯️', '#efe5d8', 'SMALL BATCH', 3),
  ('bottle', 'Refill Bottle', 'Double-wall steel · keeps it cold', 38, '🧴', '#dce8e7', 'ON THE GO', 4),
  ('notebook', 'The Little Notebook', 'Recycled paper · 160 dotted pages', 16, '📔', '#e9e1d5', 'A FRESH PAGE', 5),
  ('socks', 'Cloud Soft Socks', 'Organic cotton blend · one cozy pair', 18, '🧦', '#e7e6ed', 'A LITTLE TREAT', 6)
on conflict (id) do nothing;

alter table public.products enable row level security;
revoke all on public.products from anon, authenticated;
grant select on public.products to anon, authenticated;
create policy "Anyone can view active products"
  on public.products for select
  to anon, authenticated
  using (is_active);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users (id) on delete set null,
  customer_name text not null,
  email text not null,
  phone text not null,
  address_line1 text not null,
  address_line2 text,
  city text not null,
  state text not null,
  postal_code text not null,
  country text not null,
  coupon_code text,
  subtotal_inr numeric(10, 2) not null,
  discount_inr numeric(10, 2) not null,
  shipping_inr numeric(10, 2) not null,
  tax_inr numeric(10, 2) not null default 0,
  total_inr numeric(10, 2) not null,
  status text not null default 'payment_pending' check (status in ('payment_pending', 'paid', 'cancelled')),
  created_at timestamptz not null default now()
);

create table public.order_items (
  id bigint generated always as identity primary key,
  order_id uuid not null references public.orders (id) on delete cascade,
  product_id text not null references public.products (id),
  product_name text not null,
  quantity integer not null check (quantity between 1 and 99),
  unit_price_inr numeric(10, 2) not null check (unit_price_inr > 0),
  line_total_inr numeric(10, 2) not null check (line_total_inr > 0)
);

alter table public.orders enable row level security;
alter table public.order_items enable row level security;
revoke all on public.orders, public.order_items from anon, authenticated;

create or replace function public.create_order(
  p_items jsonb,
  p_customer jsonb,
  p_coupon_code text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_item record;
  v_product public.products%rowtype;
  v_customer_name text;
  v_email text;
  v_phone text;
  v_address_line1 text;
  v_address_line2 text;
  v_city text;
  v_state text;
  v_postal_code text;
  v_country text;
  v_coupon_code text := nullif(upper(trim(p_coupon_code)), '');
  v_subtotal numeric(10, 2) := 0;
  v_discount numeric(10, 2) := 0;
  v_shipping numeric(10, 2) := 0;
  v_tax numeric(10, 2) := 0;
  v_order_id uuid;
  v_item_count integer := 0;
begin
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'Add at least one item to your bag.';
  end if;
  if jsonb_array_length(p_items) > 25 then
    raise exception 'An order can contain at most 25 item lines.';
  end if;
  if jsonb_typeof(p_customer) <> 'object' then
    raise exception 'Delivery details are required.';
  end if;

  v_customer_name := nullif(trim(p_customer ->> 'full_name'), '');
  v_email := nullif(trim(p_customer ->> 'email'), '');
  v_phone := nullif(trim(p_customer ->> 'phone'), '');
  v_address_line1 := nullif(trim(p_customer ->> 'address_line1'), '');
  v_address_line2 := nullif(trim(p_customer ->> 'address_line2'), '');
  v_city := nullif(trim(p_customer ->> 'city'), '');
  v_state := nullif(trim(p_customer ->> 'state'), '');
  v_postal_code := nullif(trim(p_customer ->> 'postal_code'), '');
  v_country := nullif(trim(p_customer ->> 'country'), '');

  if v_customer_name is null or length(v_customer_name) > 120
    or v_email is null or length(v_email) > 254 or v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
    or v_phone is null or length(v_phone) < 6 or length(v_phone) > 30
    or v_address_line1 is null or length(v_address_line1) > 200
    or (v_address_line2 is not null and length(v_address_line2) > 200)
    or v_city is null or length(v_city) > 100
    or v_state is null or length(v_state) > 100
    or v_postal_code is null or length(v_postal_code) > 20
    or v_country is null or length(v_country) > 100 then
    raise exception 'Check the required delivery details and try again.';
  end if;

  for v_item in
    select item.product_id, sum(item.quantity)::integer as quantity
    from jsonb_to_recordset(p_items) as item(product_id text, quantity integer)
    group by item.product_id
  loop
    if v_item.product_id is null or v_item.quantity is null or v_item.quantity < 1 or v_item.quantity > 99 then
      raise exception 'Invalid product or quantity.';
    end if;
    select * into v_product
      from public.products
      where id = v_item.product_id and is_active;
    if not found then
      raise exception 'A product in your bag is no longer available.';
    end if;
    v_item_count := v_item_count + 1;
    v_subtotal := v_subtotal + v_product.price_inr * v_item.quantity;
  end loop;

  if v_item_count = 0 or v_item_count > 25 then
    raise exception 'Your bag contains invalid items.';
  end if;

  if v_coupon_code = 'SAVE10' then
    v_discount := round(v_subtotal * 0.10, 2);
  elsif v_coupon_code = 'WELCOME15' and v_subtotal >= 100 then
    v_discount := round(v_subtotal * 0.15, 2);
  elsif v_coupon_code = 'FREESHIP' then
    v_shipping := 0;
  elsif v_coupon_code is not null then
    raise exception 'This promo code is invalid or does not meet its minimum order.';
  end if;

  if v_coupon_code is distinct from 'FREESHIP' and v_subtotal < 75 then
    v_shipping := 5.95;
  end if;

  insert into public.orders (
    user_id, customer_name, email, phone, address_line1, address_line2,
    city, state, postal_code, country, coupon_code,
    subtotal_inr, discount_inr, shipping_inr, tax_inr, total_inr
  )
  values (
    auth.uid(), v_customer_name, v_email, v_phone, v_address_line1, v_address_line2,
    v_city, v_state, v_postal_code, v_country, v_coupon_code,
    v_subtotal, v_discount, v_shipping, v_tax, v_subtotal - v_discount + v_shipping + v_tax
  )
  returning id into v_order_id;

  insert into public.order_items (order_id, product_id, product_name, quantity, unit_price_inr, line_total_inr)
  select v_order_id, product.id, product.name, item.quantity,
    product.price_inr, product.price_inr * item.quantity
  from (
    select grouped.product_id, sum(grouped.quantity)::integer as quantity
    from jsonb_to_recordset(p_items) as grouped(product_id text, quantity integer)
    group by grouped.product_id
  ) as item
  join public.products as product on product.id = item.product_id and product.is_active;

  return jsonb_build_object(
    'order_id', v_order_id,
    'status', 'payment_pending',
    'subtotal_inr', v_subtotal,
    'discount_inr', v_discount,
    'shipping_inr', v_shipping,
    'tax_inr', v_tax,
    'total_inr', v_subtotal - v_discount + v_shipping + v_tax
  );
end;
$$;

revoke all on function public.create_order(jsonb, jsonb, text) from public;
grant execute on function public.create_order(jsonb, jsonb, text) to anon, authenticated;
