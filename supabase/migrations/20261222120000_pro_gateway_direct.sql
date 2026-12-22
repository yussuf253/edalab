-- ============================================================================
-- Direct Supabase access for Pro app: RLS helpers and policies
-- ============================================================================
-- Lets signed-in pro profiles read their dispatch queues, claim/update rows
-- they own (or unassigned queue rows), and manage the catalog records bound
-- to their ProProfile. Used by edalab_pro/lib/core/network/gateway/gateway_pro.dart.
-- ============================================================================

create or replace function app.current_pro_profile_id()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select p.id
  from public."ProProfile" p
  where p."accountId" = app.current_pro_account_id()
     or p."userId" = app.current_user_id()
  limit 1
$$;

create or replace function app.current_pro_type()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select p.type::text from public."ProProfile" p where p.id = app.current_pro_profile_id()
$$;

create or replace function app.current_pro_bindings()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(p.bindings, '{}'::jsonb)
  from public."ProProfile" p
  where p.id = app.current_pro_profile_id()
$$;

create or replace function app.pro_bound_has(p_key text, p_value text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from jsonb_array_elements_text(
      coalesce(app.current_pro_bindings() -> p_key, '[]'::jsonb)
    ) as v(value)
    where v.value = p_value
  )
$$;

create or replace function app.pro_bindings_empty(p_key text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_array_length(app.current_pro_bindings() -> p_key), 0) = 0
$$;

revoke all on function app.current_pro_profile_id() from public, anon;
revoke all on function app.current_pro_type() from public, anon;
revoke all on function app.current_pro_bindings() from public, anon;
revoke all on function app.pro_bound_has(text, text) from public, anon;
revoke all on function app.pro_bindings_empty(text) from public, anon;
grant execute on function app.current_pro_profile_id() to authenticated;
grant execute on function app.current_pro_type() to authenticated;
grant execute on function app.current_pro_bindings() to authenticated;
grant execute on function app.pro_bound_has(text, text) to authenticated;
grant execute on function app.pro_bindings_empty(text) to authenticated;

-- Writes on catalog tables the pro manages.
grant insert, update, delete on
  public."Doctor", public."HomeServiceProvider", public."LaundryService",
  public."ShoppingStore", public."Product", public."Pharmacy",
  public."Restaurant", public."RestaurantMenuCategory",
  public."RestaurantMenuItem", public."Appointment"
  to authenticated;

-- ---------------------------------------------------------------------------
-- Ride queue / claim
-- ---------------------------------------------------------------------------
drop policy if exists ride_pro_rider_read on public."RideBooking";
create policy ride_pro_rider_read on public."RideBooking"
  for select to authenticated
  using (
    app.current_pro_type() = 'RIDER'
    and ("driverUserId" is null or "driverUserId" = app.current_user_id())
  );

drop policy if exists ride_pro_rider_update on public."RideBooking";
create policy ride_pro_rider_update on public."RideBooking"
  for update to authenticated
  using (
    app.current_pro_type() = 'RIDER'
    and ("driverUserId" is null or "driverUserId" = app.current_user_id())
  )
  with check ("driverUserId" = app.current_user_id());

-- ---------------------------------------------------------------------------
-- Delivery / shop / provider order queues and status updates
-- ---------------------------------------------------------------------------
drop policy if exists order_pro_delivery_read on public."Order";
create policy order_pro_delivery_read on public."Order"
  for select to authenticated
  using (
    app.current_pro_type() = 'DELIVERY'
    and ("deliveryUserId" is null or "deliveryUserId" = app.current_user_id())
  );

drop policy if exists order_pro_delivery_update on public."Order";
create policy order_pro_delivery_update on public."Order"
  for update to authenticated
  using (
    app.current_pro_type() = 'DELIVERY'
    and ("deliveryUserId" is null or "deliveryUserId" = app.current_user_id())
  )
  with check ("deliveryUserId" = app.current_user_id());

drop policy if exists order_pro_shop_read on public."Order";
create policy order_pro_shop_read on public."Order"
  for select to authenticated
  using (
    app.current_pro_type() = 'SHOP'
    and "moduleType"::text in ('SHOPPING', 'FOOD', 'PHARMACY')
  );

drop policy if exists order_pro_shop_update on public."Order";
create policy order_pro_shop_update on public."Order"
  for update to authenticated
  using (
    app.current_pro_type() = 'SHOP'
    and "moduleType"::text in ('SHOPPING', 'FOOD', 'PHARMACY')
  )
  with check (
    app.current_pro_type() = 'SHOP'
    and "moduleType"::text in ('SHOPPING', 'FOOD', 'PHARMACY')
  );

drop policy if exists order_pro_provider_read on public."Order";
create policy order_pro_provider_read on public."Order"
  for select to authenticated
  using (
    app.current_pro_type() = 'PROVIDER'
    and "moduleType"::text in ('HOME_SERVICES', 'LAUNDRY', 'HOUSE_HELP')
  );

drop policy if exists order_pro_provider_update on public."Order";
create policy order_pro_provider_update on public."Order"
  for update to authenticated
  using (
    app.current_pro_type() = 'PROVIDER'
    and "moduleType"::text in ('HOME_SERVICES', 'LAUNDRY', 'HOUSE_HELP')
  )
  with check (
    app.current_pro_type() = 'PROVIDER'
    and "moduleType"::text in ('HOME_SERVICES', 'LAUNDRY', 'HOUSE_HELP')
  );

create or replace function app.pro_can_read_order(p_order_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public."Order" o
    where o.id = p_order_id
      and (
        (app.current_pro_type() = 'DELIVERY'
          and (o."deliveryUserId" is null or o."deliveryUserId" = app.current_user_id()))
        or (app.current_pro_type() = 'SHOP'
          and o."moduleType"::text in ('SHOPPING', 'FOOD', 'PHARMACY'))
        or (app.current_pro_type() = 'PROVIDER'
          and o."moduleType"::text in ('HOME_SERVICES', 'LAUNDRY', 'HOUSE_HELP'))
      )
  )
$$;

revoke all on function app.pro_can_read_order(text) from public, anon;
grant execute on function app.pro_can_read_order(text) to authenticated;

drop policy if exists order_item_pro_read on public."OrderItem";
create policy order_item_pro_read on public."OrderItem"
  for select to authenticated
  using (app.pro_can_read_order("orderId"));

-- Customer contact summary for queue cards (RLS keeps User/Address private).
create or replace function public.pro_customer_briefs(p_ids text[])
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_object_agg(u.id, jsonb_build_object(
    'firstName', u."firstName",
    'lastName', u."lastName",
    'phone', u.phone,
    'address', (
      select a."line1" from public."Address" a
      where a."userId" = u.id
      order by a."isDefault" desc nulls last
      limit 1
    )
  )), '{}'::jsonb)
  from public."User" u
  where u.id = any(coalesce(p_ids, array[]::text[]))
$$;

revoke all on function public.pro_customer_briefs(text[]) from public, anon;
grant execute on function public.pro_customer_briefs(text[]) to authenticated;

-- ---------------------------------------------------------------------------
-- Doctor appointments
-- ---------------------------------------------------------------------------
drop policy if exists appointment_pro_doctor_read on public."Appointment";
create policy appointment_pro_doctor_read on public."Appointment"
  for select to authenticated
  using (
    app.current_pro_type() = 'DOCTOR'
    and (
      app.pro_bindings_empty('doctorIds')
      or app.pro_bound_has('doctorIds', "doctorId")
    )
  );

drop policy if exists appointment_pro_doctor_update on public."Appointment";
create policy appointment_pro_doctor_update on public."Appointment"
  for update to authenticated
  using (
    app.current_pro_type() = 'DOCTOR'
    and (
      app.pro_bindings_empty('doctorIds')
      or app.pro_bound_has('doctorIds', "doctorId")
    )
  )
  with check (
    app.current_pro_type() = 'DOCTOR'
    and (
      app.pro_bindings_empty('doctorIds')
      or app.pro_bound_has('doctorIds', "doctorId")
    )
  );

-- ---------------------------------------------------------------------------
-- Bound catalog records the pro can manage
-- ---------------------------------------------------------------------------
drop policy if exists doctor_pro_manage on public."Doctor";
create policy doctor_pro_manage on public."Doctor"
  for all to authenticated
  using (
    app.current_pro_type() = 'DOCTOR'
    and (
      app.pro_bound_has('doctorIds', id)
      or app.pro_bindings_empty('doctorIds')
    )
  )
  with check (
    app.current_pro_type() = 'DOCTOR'
    and (
      app.pro_bound_has('doctorIds', id)
      or app.pro_bindings_empty('doctorIds')
    )
  );

drop policy if exists provider_pro_manage on public."HomeServiceProvider";
create policy provider_pro_manage on public."HomeServiceProvider"
  for all to authenticated
  using (app.current_pro_type() = 'PROVIDER' and app.pro_bound_has('providerIds', id))
  with check (app.current_pro_type() = 'PROVIDER' and app.pro_bound_has('providerIds', id));

drop policy if exists laundry_pro_manage on public."LaundryService";
create policy laundry_pro_manage on public."LaundryService"
  for all to authenticated
  using (
    app.current_pro_type() = 'PROVIDER'
    and (
      app.pro_bound_has('laundryServiceIds', id)
      or "providerUserId" = app.current_user_id()
    )
  )
  with check (
    app.current_pro_type() = 'PROVIDER'
    and (
      app.pro_bound_has('laundryServiceIds', id)
      or "providerUserId" = app.current_user_id()
    )
  );

drop policy if exists store_pro_manage on public."ShoppingStore";
create policy store_pro_manage on public."ShoppingStore"
  for all to authenticated
  using (app.current_pro_type() = 'SHOP' and app.pro_bound_has('shoppingStoreIds', id))
  with check (app.current_pro_type() = 'SHOP' and app.pro_bound_has('shoppingStoreIds', id));

drop policy if exists product_pro_manage on public."Product";
create policy product_pro_manage on public."Product"
  for all to authenticated
  using (
    app.current_pro_type() = 'SHOP'
    and (
      app.pro_bound_has('shoppingStoreIds', coalesce("shopId", ''))
      or (
        "moduleType"::text = 'PHARMACY'
        and app.pro_bound_has(
          'pharmacyBusinesses',
          coalesce(metadata ->> 'sourceBusiness', '')
        )
      )
    )
  )
  with check (
    app.current_pro_type() = 'SHOP'
    and (
      app.pro_bound_has('shoppingStoreIds', coalesce("shopId", ''))
      or (
        "moduleType"::text = 'PHARMACY'
        and metadata ->> 'sourceBusiness' is not null
      )
    )
  );

drop policy if exists pharmacy_pro_manage on public."Pharmacy";
create policy pharmacy_pro_manage on public."Pharmacy"
  for all to authenticated
  using (
    app.current_pro_type() = 'SHOP'
    and (
      app.pro_bound_has('pharmacyBusinesses', name)
      or app.pro_bound_has('pharmacyBusinesses', id)
    )
  )
  with check (
    app.current_pro_type() = 'SHOP'
    and (
      app.pro_bound_has('pharmacyBusinesses', name)
      or app.pro_bound_has('pharmacyBusinesses', id)
    )
  );

drop policy if exists restaurant_pro_manage on public."Restaurant";
create policy restaurant_pro_manage on public."Restaurant"
  for all to authenticated
  using (
    app.current_pro_type() = 'SHOP'
    and (
      app.pro_bound_has('restaurantIds', id)
      or app.pro_bound_has('restaurantNames', name)
    )
  )
  with check (
    app.current_pro_type() = 'SHOP'
    and (
      app.pro_bound_has('restaurantIds', id)
      or app.pro_bound_has('restaurantNames', name)
    )
  );

drop policy if exists menu_category_pro_manage on public."RestaurantMenuCategory";
create policy menu_category_pro_manage on public."RestaurantMenuCategory"
  for all to authenticated
  using (app.current_pro_type() = 'SHOP' and app.pro_bound_has('restaurantIds', "restaurantId"))
  with check (app.current_pro_type() = 'SHOP' and app.pro_bound_has('restaurantIds', "restaurantId"));

drop policy if exists menu_item_pro_manage on public."RestaurantMenuItem";
create policy menu_item_pro_manage on public."RestaurantMenuItem"
  for all to authenticated
  using (app.current_pro_type() = 'SHOP' and app.pro_bound_has('restaurantIds', "restaurantId"))
  with check (app.current_pro_type() = 'SHOP' and app.pro_bound_has('restaurantIds', "restaurantId"));

-- ---------------------------------------------------------------------------
-- Pro registration: create ProAccount row for the signed-in auth user.
-- ---------------------------------------------------------------------------
create or replace function public.pro_register_account(
  p_full_name text,
  p_email text,
  p_phone text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_id text;
  v_row public."ProAccount";
begin
  if v_uid is null then
    raise exception 'Authentication required.';
  end if;

  select * into v_row from public."ProAccount" where auth_uid = v_uid limit 1;
  if not found then
    v_id := 'pro' || replace(gen_random_uuid()::text, '-', '');
    insert into public."ProAccount" (id, email, "fullName", phone, auth_uid)
    values (v_id, lower(trim(p_email)), trim(p_full_name), nullif(trim(coalesce(p_phone, '')), ''), v_uid)
    returning * into v_row;
  end if;

  return jsonb_build_object(
    'id', v_row.id,
    'email', v_row.email,
    'fullName', v_row."fullName",
    'phone', v_row.phone,
    'avatarUrl', v_row."avatarUrl",
    'banned', v_row.banned,
    'banReason', v_row."banReason"
  );
end;
$$;

revoke all on function public.pro_register_account(text, text, text) from public, anon;
grant execute on function public.pro_register_account(text, text, text) to authenticated;
