// Supabase Edge Function. Only allow explicitly configured user IDs.
const env = (name:string) => Deno.env.get(name) ?? "";
const error = (status:number) => Response.json({error:"Servizio non disponibile"},{status});
Deno.serve(async req => {
 try {
  if(req.method!=="POST") return error(405);
  const authorization=req.headers.get("authorization")??"";
  const user=await fetch(env("SUPABASE_URL")+"/auth/v1/user",{
   headers:{authorization,apikey:env("SUPABASE_ANON_KEY")}
  });
  if(!user.ok) return error(401);
  const {id}=await user.json();
  if(!id||!env("MAPS_USERS").split(",").includes(id))return error(403);
  const key=env("GOOGLE_MAPS_KEY");
  if(!key)return error(503);
  const input=await req.text();
  if(input.length>8000)return error(413);
  const b=JSON.parse(input);
  const address=(v:unknown)=>{
    if(typeof v!=="string"||!v.trim()||v.length>300)throw Error();
    return {address:v.trim()};
  };
  const post=(url:string,body:object,mask:string)=>fetch(url,{
   method:"POST",headers:{"Content-Type":"application/json","X-Goog-Api-Key":key,"X-Goog-FieldMask":mask},body:JSON.stringify(body)
  });
  let result:Response;
  switch(b.action){
   case "places":
    result=await post("https://places.googleapis.com/v1/places:autocomplete",{input:address(b.input).address,languageCode:"it",regionCode:"it",includedRegionCodes:["it"]},"suggestions.placePrediction.text.text");
    break;
   case "route":{
    if(!Array.isArray(b.via)||b.via.length>25)return error(400);
    result=await post("https://routes.googleapis.com/directions/v2:computeRoutes",{
     origin:address(b.from),destination:address(b.to),intermediates:b.via.map(address),
     travelMode:"DRIVE",languageCode:"it-IT",regionCode:"it",computeAlternativeRoutes:b.via.length===0,
     routeModifiers:{avoidHighways:!!b.avoidHighways,avoidFerries:!!b.avoidFerries,avoidTolls:!!b.avoidTolls}
    },"routes.distanceMeters,routes.duration");
    break;
   }
   case "reverse":
   case "geocode":{
    const query=new URLSearchParams({language:"it",region:"it",key});
    if(b.action==="reverse")query.set("latlng",address(b.point).address);
    else query.set("address",address(b.address).address);
    result=await fetch("https://maps.googleapis.com/maps/api/geocode/json?"+query);
    break;
   }
   default:return error(400);
  }
  if(!result.ok)return error(502);
  return Response.json(await result.json(),{headers:{"Cache-Control":"no-store"}});
 }catch{return error(400);}
});
