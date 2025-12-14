create table public.customers (
  id uuid primary key references auth.users(id) on delete cascade, 
  name text not null,
  surname text not null,
  telephone text not null,
  address text not null,
  created_at timestamp default now(),
  updated_at timestamp default now()
);


create table public.orders (
  id bigserial primary key,
  customer_id uuid references public.customers(id),
  status text not null,
  final_price decimal(10,2) not null,
  created_at timestamp default now(),
  updated_at timestamp default now()  
);

create table public.items (
  id bigserial primary key,
  name text not null,
  description text,
  price decimal(10,2) not null,
  stock int not null,
  created_at timestamp default now(),
  updated_at timestamp default now()
);

create table public.item_hist (
  id bigserial primary key,
  item_id bigint references public.items(id),
  price_before decimal(10,2) not null,
  price_after decimal(10,2) not null,
  created_at timestamp default now(),
  updated_at timestamp default now()
);

create table public.order_items (
  order_id bigint references public.orders(id),
  item_id bigint references public.items(id),
  quantity int not null default 1,
  price decimal(10,2) not null
);

insert into public.customers (id, name, surname, telephone, address)
values ('23b619c3-5b14-4f56-896c-aaf2e1637adc', 'Urša', 'Klun', '+38641432122', 'Nova ulica 9, 1000 Ljubljana');

insert into public.customers (id, name, surname, telephone, address)
values ('9a52d56d-addf-4d1f-b9a1-deeb61804b05', 'Janez', 'Novak', '+38641432422', 'Tacenska cesta 123, 1000 Ljubljana');

insert into public.items (name, description, price, stock) values ('MILKA čokolada', 'Mlečna čokolada, 200g', 1.99, 23);
insert into public.items (name, description, price, stock) values ('Sadni jogurt', 'Jogurt z okusom maline, 100g', 0.99, 32);
insert into public.items (name, description, price, stock) values ('Bobi palčke', 'Bobi palčke z arašidi', 3.59, 28);
insert into public.items (name, description, price, stock) values ('ARGETA pašteta', null, 0.59, 31);
insert into public.items (name, description, price, stock) values ('Piškoti Kekec', 'Masleni piškoti znamke Kekec', 11.99, 201);
insert into public.items (name, description, price, stock) values ('Čips Pombar', 'Čips pombar z okusom paprike', 3.59, 31);

create type order_item as (
  item_id int,
  amount int
);

create or replace procedure insertOrderWithItems(
    customerId uuid,
    items order_item[]
)
language plpgsql
as $$
declare
    new_order_id int;
begin
    insert into public.orders(customer_id, status, final_price)
    values (customerId, 'NAROČENO', 0)
    returning id into new_order_id;

    insert into public.order_items(order_id, item_id, quantity, price)
    select
        new_order_id,
        it.item_id,
        it.amount,
        pi.price
    from unnest(items) as it(item_id, amount)
    join public.items pi on pi.id = it.item_id;

    update public.orders
    set final_price = (
        select sum(quantity * price)
        from public.order_items
        where order_id = new_order_id)
    where id = new_order_id;
end;
$$;

call insertOrderWithItems('23b619c3-5b14-4f56-896c-aaf2e1637adc', array[(5,2), (1,3), (3,2)]::order_item[]);
call insertOrderWithItems('23b619c3-5b14-4f56-896c-aaf2e1637adc', array[(2,4)]::order_item[]);
call insertOrderWithItems('23b619c3-5b14-4f56-896c-aaf2e1637adc', array[(2,3)]::order_item[]);
call insertOrderWithItems('9a52d56d-addf-4d1f-b9a1-deeb61804b05', array[(1,4)]::order_item[]);
call insertOrderWithItems('9a52d56d-addf-4d1f-b9a1-deeb61804b05', array[(2,5), (6,3)]::order_item[]);

alter table public.customers enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.items enable row level security;
alter table public.item_hist enable row level security;


-- select customer
create policy "Customer can see their own data only"
on public.customers
for select using ((select auth.uid()) = id);

-- insert customer
create policy "Customer can create profile"
on public.customers
for insert to authenticated with check ((select auth.uid()) = id);

-- update customer
create policy "Customer can update their own data"
on public.customers for update
to authenticated
using ((select auth.uid()) = id);

-- delete customer
create policy "Customer can delete their own data"
on public.customers for delete
to authenticated
using ((select auth.uid()) = id);

-- select order
create policy "Only customer can access his orders"
on public.orders
for select using ((select auth.uid()) = customer_id);

-- insert order
create policy "Only customer can add order"
on public.orders
for insert to authenticated with check ((select auth.uid()) = customer_id);

-- update order - customer can not update order, can only delete it and make new one

-- delete order
create policy "Customer can delete their own order"
on public.orders for delete
to authenticated
using ((select auth.uid()) = customer_id);

-- select items - all public can see it, but not inserting, updating, deleting
create policy "All can see items"
on public.items for select using (true);

-- select items of order - only customer with this order can see it
create policy "Owner of order can access items of order"
on public.order_items for select using
( exists (select 1 from public.orders ord where ord.id = public.order_items.order_id and ord.customer_id = auth.uid()));

-- insert items of order - only owner of orde can insert it
create policy "Owner of order can access items of order"
on public.order_items for insert with check
( exists (select 1 from public.orders ord where ord.id = public.order_items.order_id and ord.customer_id = auth.uid()));

-- select items hist - all can see the changes in price
create policy "All can access hist of items"
on public.item_hist for select using
(true);

--view
create or replace view order_aggregrator as
select 
ord.id as order_id,
ord.customer_id as customer_id,
ord.created_at as order_date,
ord.final_price as final_price,
ord.status as order_status,
json_agg(
  json_build_object('name', it.name, 'quantity', ord_it.quantity, 'price', ord_it.price)
)
from public.orders ord
join public.order_items ord_it on ord.id = ord_it.order_id
join public.items it on it.id = ord_it.item_id
group by ord.id;

--select * from order_aggregrator;


-- triggers
create or replace function trigger_time_update()
returns trigger as $$
begin
new.updated_at = now();
return new;
end
$$ language plpgsql;

create trigger updated_time_customer
before update on public.customers
for each row execute function trigger_time_update();
--update public.customers set Name = 'Urška' where id = '23b619c3-5b14-4f56-896c-aaf2e1637adc';

create trigger updated_time_order
before update on public.orders
for each row execute function trigger_time_update();

create trigger updated_time_items
before update on public.items
for each row execute function trigger_time_update();

create trigger updated_time_item_hist
before update on public.item_hist
for each row execute function trigger_time_update();

create or replace function log_item_changes()
returns trigger as $$
begin
  insert into public.item_hist (item_id, price_before, price_after, created_at, updated_at)
  values (NEW.id, OLD.price, NEW.price, now(), now());
  return new;
end;
$$ language plpgsql;

create trigger insert_items_hist
before update on public.items
for each row execute function log_item_changes();

--update public.items set price = '0.45' where id = 2;
--update public.items set price = '0.99' where id = 2;

create or replace function item_stock_decrease()
returns trigger as $$
begin
update public.items set stock = stock - NEW.quantity where id = NEW.item_id;
return new;
end;
$$ language plpgsql;

create or replace trigger decrese_stock
before insert on public.order_items
for each row execute function item_stock_decrease();

call insertOrderWithItems('9a52d56d-addf-4d1f-b9a1-deeb61804b05', array[(1,4)]::order_item[]);

--select * from public.orders limit 1;

create extension if not exists pg_cron;

create table deleted_order_sums(
  id bigserial primary key,
  order_sum decimal(10,2) NOT NULL,
  deleted_at timestamp default now()
);

create or replace function delete_older_orders()
returns void 
 as $$
  declare deleted_sum decimal(10,2);
begin
  select coalesce(sum(final_price),0) into deleted_sum
  from orders
  where created_at < DATE_TRUNC('day', now()) - INTERVAL '7 days';

  insert into deleted_order_sums (order_sum) values (deleted_sum);

  delete from orders
  where created_at < DATE_TRUNC('day', now()) - INTERVAL '7 days';
end;
$$ language plpgsql;

--select delete_older_orders();

select cron.schedule('delete old orders', '0 0 * * *', 'select delete_older_orders()'); -- daily delete older orders than 1 week

--select * from cron.job
