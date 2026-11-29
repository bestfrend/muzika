import webpush from "npm:web-push@3.6.7";
import {createClient} from "npm:@supabase/supabase-js@2";
Deno.serve(async req=>{
 const secret=Deno.env.get("PUSH_WORKER_SECRET");
 if(req.method!=="POST"||!secret||req.headers.get("x-worker-secret")!==secret) return new Response("Forbidden",{status:403});
 const db=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
 webpush.setVapidDetails(Deno.env.get("VAPID_SUBJECT")!,Deno.env.get("VAPID_PUBLIC_KEY")!,Deno.env.get("VAPID_PRIVATE_KEY")!);
 const {data:events,error:e}=await db.from("admin_push_events").select("*").order("id").limit(50);
 const {data:devices,error:d}=await db.from("admin_push_devices").select("*");
 if(e||d)return new Response("Database error",{status:500});
 for(const event of events){
 let failed=false;
 if(Date.now()-Date.parse(event.created_at)<300000){
 for(const device of devices){
 if(!device.endpoint.startsWith("https://fcm.googleapis.com/")||device.subscription.endpoint!==device.endpoint)continue;
 if(Date.parse(device.created_at)>Date.parse(event.created_at))continue;
 if(!(event.kind==="registration"?device.registrations:device.online))continue;
 try{await webpush.sendNotification(device.subscription,JSON.stringify({kind:event.kind,online_count:event.online_count}),{TTL:120,timeout:5000});}
 catch(err){if(err.statusCode===404||err.statusCode===410){await db.from("admin_push_devices").delete().eq("endpoint",device.endpoint);}else failed=true;}
 }
 }
 if(!failed)await db.from("admin_push_events").delete().eq("id",event.id);
 }
 return new Response("OK");
});
