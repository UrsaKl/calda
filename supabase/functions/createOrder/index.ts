import { serve } from "https://deno.land/std/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!; // use service role for server-side

serve(async (req) => {
const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  try {
    const body = await req.json();
    const { order, orderItems } = body; // json z order in order itemi

    const orderToInsert = { customer_id: order.customer_id, status: "NAROČENO", final_price: 0 };
    // vnesemo nov order
    const { data: newOrder, error: orderError } = await supabase
      .from("orders")
      .insert(orderToInsert)
      .select()
      .single();

    if (orderError) throw orderError;

    // itemi glede na order
    const itemsWithOrderId = orderItems.map(items => ({ ...items, order_id: newOrder.id }));
    const { error: itemsError } = await supabase
      .from("order_items")
      .insert(itemsWithOrderId);

    if (itemsError) throw itemsError;

    // izračunamo final price
    const finalPrice = itemsWithOrderId.reduce((acc, item) => acc + (item.price * item.quantity), 0);

    // posodobimo polje final_price z izračunano vrednostjp
    const {error: finalPriceOrderError } = await supabase.from("orders").update({final_price : finalPrice}).eq("id", newOrder.id).select().single();

    if (finalPriceOrderError) throw finalPriceOrderError;

    const {data: allOrders, error: totalPriceAllOrdersError} = await supabase.from("orders").select("final_price");

    if (totalPriceAllOrdersError) throw totalPriceAllOrdersError;

    const totalPriceAllOrders = allOrders.reduce((acc, order) => acc + order.final_price, 0);

    return new Response(JSON.stringify({ message: "Order created", totalPriceAllOrders }), { status: 200 });

  } catch (err) {
    return new Response(JSON.stringify({ error: err.message }), { status: 500 });
  }
});