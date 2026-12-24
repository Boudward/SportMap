/* INVENTAIRE DES SITES – application – version 1.22.0 (structure reprise de Stades 3M 4.21.0) */
const INVITE=/type=(invite|recovery)/.test(location.hash); // lien d'invitation ou de réinitialisation reçu par e-mail
const ENVS = window.SI_ENVS||{}, TITRE0 = document.title;
function envDuLien(){ // lien d'invitation ou de réinitialisation : la base est déduite de l'émetteur du jeton
 try{const t=(location.hash.match(/access_token=([^&]+)/)||[])[1];if(!t)return null;const p=JSON.parse(atob(t.split(".")[1].replace(/-/g,"+").replace(/_/g,"/")));for(const k in ENVS)if(p.iss&&p.iss.indexOf(new URL(ENVS[k].url).host)>=0)return k}catch(e){}return null}
let ENV = envDuLien() || sessionStorage.getItem("si_env") || "prod";if(!ENVS[ENV])ENV="prod";
let sb = supabase.createClient(ENVS[ENV].url, ENVS[ENV].key);
function appliquerEnv(){sessionStorage.setItem("si_env",ENV);const t=ENV==="test";document.getElementById("envb").classList.toggle("hide",!t);document.title=(t?"[TEST] ":"")+TITRE0;const p=document.getElementById("pdet");if(p)p.classList.toggle("hide",!PH())}
const $ = id => document.getElementById(id);
const ROLES = {admin:"Admin",responsable_service:"Responsable de service technique",referent_technique:"Référent technique",referent_comptable:"Référent comptable",referent_marche:"Référent marché",superviseur:"Superviseur"};
const NOTICE = {admin:"notices/notice_administrateur.html",responsable_service:"notices/notice_administrateur.html",referent_technique:"notices/notice_referent_technique.html"};
const ED=["admin","responsable_service","referent_technique"], STAFF=["admin","responsable_service"];
const SPROP={ville:"Ville",metropole:"Métropole"}, SSEC={est:"Est",ouest:"Ouest"};
const SCAT={gymnase:"Gymnase",salle_sports:"Salle de sports",stade:"Stade",multisports:"Multisports / City-stade",basket:"Basket",tennis:"Tennis",peps:"PEPS",boulodrome:"Boulodrome",piscine:"Piscine",tennis_table:"Tennis de table",agres_fitness:"Agrès",autre:"Autre"};
const CCOL={gymnase:"#1a73e8",salle_sports:"#9334e6",stade:"#188038",multisports:"#d93025",basket:"#b06000",tennis:"#9e9d24",peps:"#e8710a",boulodrome:"#f9ab00",piscine:"#12b5cb",tennis_table:"#795548",agres_fitness:"#d01884",autre:"#5f6368"}; // palette Google
const CENTRE=(window.SI_CARTE&&window.SI_CARTE.centre)||[43.6108,3.8767],ZOOM=(window.SI_CARTE&&window.SI_CARTE.zoom)||12; // Montpellier
let TYPO=[]; // typologies : [{code, designation, ordre}] (table typologies)
const tlab=c=>{const t=TYPO.find(x=>x.code===c);return t?t.designation:c?c+" (hors liste)":""};
let me, sites=[], tab="m", POS=null, SORT={k:"nom",d:1};
const esc = s => String(s??"").replace(/[&<>"']/g, c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const opts = (o,all)=>(all!=null?`<option value="">${all}</option>`:"")+Object.entries(o).map(([k,v])=>`<option value="${k}">${esc(v)}</option>`).join("");
const norm = s => String(s??"").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g,"").trim();
const tlTime=d=>new Date(d).toLocaleString("fr-FR",{dateStyle:"short",timeStyle:"short"}), dDay=d=>new Date(d).toLocaleDateString("fr-FR");
const today=()=>new Date().toISOString().slice(0,10);
const nm=()=>`${me.prenom||""} ${me.nom||""}`.trim()||me.email;
const role=()=>me.role, canEd=()=>me&&me.actif&&ED.includes(me.role), canCpt=()=>canEd()||(me&&me.actif&&me.role==="referent_comptable"),canNc=()=>me&&me.actif&&me.role!=="superviseur", // nom court : tous sauf le superviseur
  staff=()=>me&&STAFF.includes(me.role);
const hasGeo=s=>s&&s.latitude!=null&&s.longitude!=null&&s.latitude!==""&&!isNaN(+s.latitude);
const colOf=s=>CCOL[s.categorie_site]||CCOL.autre; // couleur de la catégorie, Ville comme Métropole
const km=(a,b)=>{const R=6371,r=x=>x*Math.PI/180,dA=r(b[0]-a[0]),dO=r(b[1]-a[1]),h=Math.sin(dA/2)**2+Math.cos(r(a[0]))*Math.cos(r(b[0]))*Math.sin(dO/2)**2;return 2*R*Math.asin(Math.sqrt(h))};
const TRASH='<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6h18"/><path d="M8 6V4h8v2"/><path d="M19 6l-1 14H6L5 6"/></svg>';
document.querySelectorAll("[data-close]").forEach(b=>b.onclick=()=>b.closest("dialog").close());

// ===== CONNEXION (identique à Stades 3M : e-mail + mot de passe, demande de compte, mot de passe oublié) =====
let signup=false;
$("tog").onclick=()=>{signup=!signup;$("pwb").classList.toggle("hide",signup);$("lmsg").style.color="";$("sg").classList.toggle("hide",!signup);$("lt").textContent=signup?"Demande de création de compte":"Connexion";
 $("go").textContent=signup?"Envoyer la demande":"Se connecter";$("tog").textContent=signup?"J'ai déjà un compte":"Demander un compte";$("lmsg").textContent=""};
$("go").onclick=async()=>{$("lmsg").style.color="";
 const email=$("em").value,password=$("pw").value;
 if(signup){
  if(![$("sn"),$("sp"),$("ss"),$("sf"),$("em")].every(i=>i.value.trim())){$("lmsg").textContent="Renseignez tous les champs.";return}
  const {error}=await sb.from("demandes_compte").insert({nom:$("sn").value.trim(),prenom:$("sp").value.trim(),societe:$("ss").value.trim(),fonction:$("sf").value.trim(),email:email.trim()});
  if(error){$("lmsg").textContent="Demande impossible : "+errMsg(error);return}
  $("lmsg").style.color="var(--ok)";$("lmsg").textContent="Demande envoyée. L'administrateur l'examinera puis vous invitera par e-mail à choisir votre mot de passe.";return}
 const {error}=await sb.auth.signInWithPassword({email,password});
 if(error)$("lmsg").textContent=/fetch|network|NetworkError/i.test(error.message||"")?"Connexion au serveur impossible : vérifiez votre réseau et que le projet Supabase est actif.":"Connexion impossible : vérifiez l'e-mail et le mot de passe.";else start()};
$("pw").addEventListener("keydown",e=>{if(e.key==="Enter")$("go").click()});
$("out").onclick=async()=>{await sb.auth.signOut();location.reload()};
$("lt").onclick=()=>{if(!ENVS.test)return;ENV=ENV==="test"?"prod":"test";sb=supabase.createClient(ENVS[ENV].url,ENVS[ENV].key);appliquerEnv();$("lmsg").textContent=""}; // lien invisible : bascule prod <-> test
$("fgt").onclick=async()=>{const m=$("em").value.trim();$("lmsg").style.color="";if(!m){$("lmsg").textContent="Saisissez d'abord votre adresse e-mail.";return}
 const {error}=await sb.auth.resetPasswordForEmail(m,{redirectTo:location.origin+location.pathname});$("lmsg").style.color=error?"":"var(--ok)";$("lmsg").textContent=error?errMsg(error):"Si cette adresse correspond à un compte, un lien de réinitialisation vient d'être envoyé."};
$("dPw").addEventListener("cancel",e=>e.preventDefault());
$("pwok").onclick=async()=>{if($("np1").value.length<12){$("pmsg").textContent="12 caractères minimum.";return}
 const {error}=await sb.auth.updateUser({password:$("np1").value});
 if(error){$("pmsg").textContent="Enregistrement impossible : "+errMsg(error);return}
 $("dPw").close();history.replaceState(null,"",location.pathname)};
sb.auth.onAuthStateChange(ev=>{if(ev==="SIGNED_OUT"&&me)location.reload()});
// ---------- Problèmes et suggestions (bouton ampoule) : tout utilisateur actif envoie, l'admin consulte, classe et traite ----------
$("sug").onclick=()=>{$("sugt").value="Amélioration";$("sugti").value="";$("sugtx").value="";$("sugm").textContent="";$("sugb").disabled=false;const adm=me.role==="admin";$("sgtabs").classList.toggle("hide",!adm);$("sgt_p").classList.toggle("hide",!(adm&&SGN>0));sgTab(adm&&SGN>0?"p":"n");$("dS").showModal()};
let SGN=0,SGM="n",SG=[],SE=null;const isPb=x=>x.type==="Problème rencontré";
function setSgn(n){SGN=n;const b=$("sug"),t=n>0?`${n} problème${n>1?"s":""} signalé${n>1?"s":""} non traité${n>1?"s":""} – Problèmes et suggestions`:"Signaler un problème ou faire une suggestion";b.classList.toggle("alert",n>0);b.title=t;b.setAttribute("aria-label",t);$("sgt_p").classList.toggle("hide",!(n>0&&me&&me.role==="admin"))}
function sgCount(d){setSgn(d.filter(x=>isPb(x)&&!x.traitee).length);$("sgn").textContent=`(${d.filter(x=>!x.traitee&&!isPb(x)).length})`;$("sgv").textContent=`(${d.filter(x=>x.traitee).length})`;$("sgp").textContent=`(${SGN})`}
function sgTab(k){SGM=["p","l","v"].includes(k)?k:"n";["n","p","l","v"].forEach(t=>{const b=$("sgt_"+t);b.classList.toggle("on",t===SGM);b.setAttribute("aria-selected",t===SGM)});$("sg_new").classList.toggle("hide",SGM!=="n");$("sg_list").classList.toggle("hide",SGM==="n");if(SGM!=="n")renderSug()}
$("sgtabs").onclick=e=>{const b=e.target.closest("[data-sgt]");if(b)sgTab(b.dataset.sgt)};
async function sugAlert(){if(!me||me.role!=="admin")return;const {data,error}=await sb.from("suggestions").select("type,traitee");if(!error)sgCount(data||[])}
$("sugb").onclick=async()=>{const ti=$("sugti").value.trim();$("sugm").style.color="";if(!ti){$("sugm").textContent="Le titre est obligatoire.";return}
 $("sugb").disabled=true;const {error}=await sb.from("suggestions").insert({auteur_id:me.id,auteur_nom:nm(),role:me.role,type:$("sugt").value,titre:ti,texte:$("sugtx").value.trim()||null});$("sugb").disabled=false;
 if(error){$("sugm").textContent="Envoi impossible : "+errMsg(error);return}
 $("sugti").value="";$("sugtx").value="";$("sugt").value="Amélioration";$("sugm").style.color="var(--ok)";$("sugm").textContent="Merci, votre message a été transmis à l'administrateur. Vous pouvez en saisir un autre.";$("sugti").focus();sugAlert()};
["sugti","sugtx","sugt"].forEach(i=>$(i).addEventListener("input",()=>{$("sugm").textContent=""}));
async function renderSug(){const {data,error}=await sb.from("suggestions").select("*").order("created_at",{ascending:false});if(error){$("sug_l").innerHTML=`<p class="msg">${esc(errMsg(error))}</p>`;return}SG=data||[];sgCount(SG);
 if(SGM==="p"&&!SGN){SGM="l";["n","p","l","v"].forEach(t=>$("sgt_"+t).classList.toggle("on",t===SGM))}
 const VUE=SG.filter(x=>SGM==="v"?x.traitee:SGM==="p"?(isPb(x)&&!x.traitee):(!x.traitee&&!isPb(x))),SPR={haute:"Haute",normale:"Normale",basse:"Basse"};
 const rowS=x=>`<div class="sgi">${isPb(x)&&!x.traitee?'<span class="tag s-att">À traiter</span> ':""}<b>${esc(x.type)}</b> – ${esc(x.titre)}<div class="sga"><select data-sp="${x.id}" aria-label="Priorité">${Object.entries(SPR).reverse().map(([k,l])=>`<option value="${k}"${(x.priorite||"normale")===k?" selected":""}>${l}</option>`).join("")}</select><label class="ck"><input type="checkbox" data-sv="${x.id}"${x.traitee?" checked":""}> Traité</label><button type="button" class="sec ic" data-se="${x.id}" title="Modifier" aria-label="Modifier">✎</button><button type="button" class="sec ic" data-sd="${x.id}" title="Supprimer" aria-label="Supprimer">${TRASH}</button></div><small class="meta">${esc(x.auteur_nom||"")} · ${esc(ROLES[x.role]||x.role||"")} · ${tlTime(x.created_at)}</small>${x.texte?`<div class="sgt">${esc(x.texte)}</div>`:""}</div>`;
 $("sug_l").innerHTML=["haute","normale","basse"].map(p=>{const L=VUE.filter(x=>(x.priorite||"normale")===p);return L.length?`<h4 class="sgp sgp-${p}">Priorité ${SPR[p].toLowerCase()} (${L.length})</h4>`+L.map(rowS).join(""):""}).join("")||`<p class="empty">${SGM==="v"?"Rien de traité pour l'instant.":SGM==="p"?"Aucun problème en cours.":"Aucune suggestion à traiter."}</p>`}
$("se_ok").onclick=async()=>{if(!$("se_ti").value.trim()){$("se_m").textContent="Le titre est obligatoire.";return}
 const {error}=await sb.from("suggestions").update({type:$("se_t").value,titre:$("se_ti").value.trim(),texte:$("se_tx").value.trim()||null}).eq("id",SE);if(error){$("se_m").textContent=errMsg(error);return}$("dSE").close();renderSug()};
$("sug_l").onclick=async e=>{const b=e.target.closest("[data-se],[data-sd]");if(!b)return;
 if(b.dataset.sd){if(!confirm("Supprimer ce message ?"))return;await sb.from("suggestions").delete().eq("id",b.dataset.sd);renderSug();return}
 const x=SG.find(s=>String(s.id)===b.dataset.se);if(!x)return;SE=x.id;$("se_t").value=x.type;$("se_ti").value=x.titre||"";$("se_tx").value=x.texte||"";$("se_m").textContent="";$("dSE").showModal()};
$("sug_l").onchange=async e=>{const c=e.target;let error;if(c.dataset.sp!==undefined)({error}=await sb.from("suggestions").update({priorite:c.value}).eq("id",c.dataset.sp));else if(c.dataset.sv!==undefined)({error}=await sb.from("suggestions").update({traitee:c.checked}).eq("id",c.dataset.sv));else return;if(error)alert(errMsg(error));renderSug()};
$("hlp").onclick=()=>window.open(NOTICE[me&&me.role]||"notices/notice_consultation.html","_blank","noopener,noreferrer");

const ERRS={sites_gps_coherent:"Latitude et longitude doivent être renseignées ensemble.",sites_position_relevee:"Cet équipement a déjà une position relevée : elle est conservée.",sites_doublon_code:"Indiquez le code AS-Tech de l'équipement conservé.",sites_doublon_lui_meme:"Un équipement ne peut pas être le doublon de lui-même.",sites_doublon_inconnu:"Le code doit être celui d'un autre équipement actif de l'inventaire.",sites_comptable_seul:"Votre profil ne peut modifier que le nom court.",sites_code_reserve:"Le code ne peut pas être modifié.",sites_cadastre_reserve:"La référence cadastrale ne peut pas être modifiée.",sites_parent_admin:"Seul l'admin peut modifier le parent.",sites_revocation_motif:"Choisissez le motif de la révocation.",sites_retablir_reserve:"Seuls l'admin et le responsable de service peuvent rétablir un équipement.",sites_code_obligatoire:"Le code ne peut pas être vidé."};
const isProv=c=>/^P\d+$/.test(c||""); // code provisoire attribué par la base (P001…), en attente du code AS-Tech
function errMsg(e){const m=(e&&e.message)||String(e);if(/Could not find the '[^']+' column|schema cache/i.test(m))return "La base de données n'est pas à jour : exécutez la dernière migration SQL.";if(/JWT expired|invalid JWT/i.test(m))return "Votre session a expiré : reconnectez-vous.";for(const k in ERRS)if(m.includes(k))return ERRS[k];
 if(e.code==="23505")return "Cet élément existe déjà (code de site en double ?).";if(e.code==="23503")return "Cet élément est utilisé ailleurs : suppression impossible.";
 if(e.code==="42501"||/row-level security|permission denied/i.test(m))return "Action non autorisée pour votre profil.";if(/Failed to fetch|NetworkError/i.test(m))return "Connexion impossible : vérifiez votre réseau.";return m}
async function allRows(t,ord){let r=[];for(let i=0;;i+=1000){const {data,error}=await sb.from(t).select("*").order(ord||"id").range(i,i+999);if(error)return{error};r=r.concat(data);if(data.length<1000)return{data:r}}}

// ===== PHOTOS (même principe que Stades 3M : compression avant envoi, stockage privé, liens signés, suppression différée) =====
const PHN=10,phKo=o=>Math.round(o/1024),phStaff=()=>staff();
let PHMAX=409600,PHL=[],PHS=[],PHZ="o",PHC=null,PHI=0,PHU={},PHST=[];
function PH(){return !(ENVS[ENV]&&ENVS[ENV].photos===false)}
async function phCfg(){if(!PH())return;const {data}=await sb.from("parametres").select("cle,valeur").eq("cle","photo_max_octets");(data||[]).forEach(r=>{if(+r.valeur>0)PHMAX=+r.valeur});if($("phko")){$("phko").value=phKo(PHMAX);$("phko").oninput()}}
async function phInit(){const p=$("pdet");if(p)p.classList.toggle("hide",!PH());if(!PH())return;await phCfg();if(phStaff())phVider()}
const phCanDel=p=>phStaff()||p.auteur_id===me.id;
async function phUrls(l){const now=Date.now(),need=l.filter(p=>!PHU[p.chemin]||PHU[p.chemin].exp<now+6e4);if(!need.length)return;const r=await sb.storage.from("photos").createSignedUrls(need.map(p=>p.chemin),3600);(r.data||[]).forEach(x=>{if(x.signedUrl)PHU[x.path]={u:x.signedUrl,exp:now+36e5}})}
const phU=p=>(PHU[p.chemin]||{}).u||"";
const phIllu=l=>l.find(p=>p.principale)||l[0];
const phGrid=(l,z)=>`<div class="phg">${l.map((p,i)=>`<button type="button" class="ph" data-ph="${i}" data-pz="${z}" aria-label="Agrandir la photo ${i+1}"><img src="${esc(phU(p))}" alt="Photo ${i+1}" loading="lazy">${p.principale?'<span class="pr">Illustration</span>':""}</button>`).join("")}</div>`;
async function phLoad(sid){const {data,error}=await sb.from("photos").select("*").eq("site_id",sid).order("created_at");if(error)return{error};await phUrls(data||[]);return{data:data||[]}}
async function phRender(o){if(!PH()||!$("phz"))return;PHC={o};const r=await phLoad(o.id);if(!$("phz"))return;
 if(r.error){$("phz").innerHTML=`<p class="msg">${esc(errMsg(r.error))}</p>`;return}PHL=r.data;const il=phIllu(PHL);
 $("phill").innerHTML=il?`<img class="illu" alt="Photo d'illustration du site" src="${esc(phU(il))}">`:"";
 $("phz").innerHTML=(PHL.length?`<h3>Photos (${PHL.length})</h3>${phGrid(PHL,"o")}${canEd()?'<p class="meta">Ouvrez une photo pour la choisir comme illustration ou la supprimer.</p>':""}`:"")
 +(canEd()&&PHL.length<PHN?`<label class="phadd">📷 Prendre une photo<input type="file" id="phf" accept="image/*" capture="environment"></label>`:"")+`<p class="msg" id="phm"></p>`}
async function phCompress(file,max){let bmp;
 try{bmp=await createImageBitmap(file,{imageOrientation:"from-image"})}catch(_){bmp=await new Promise((res,rej)=>{const u=URL.createObjectURL(file),im=new Image();im.onload=()=>{URL.revokeObjectURL(u);res(im)};im.onerror=()=>{URL.revokeObjectURL(u);rej(new Error("Format d'image non pris en charge (utilisez JPEG ou PNG)"))};im.src=u})}
 const W0=bmp.width||bmp.naturalWidth,H0=bmp.height||bmp.naturalHeight;if(!W0||!H0)throw new Error("Image illisible");
 const cv=document.createElement("canvas"),cx=cv.getContext("2d");let side=Math.min(max>1048576?3200:2048,Math.max(W0,H0)),q=.85;
 for(let n=0;n<40;n++){const s=Math.min(1,side/Math.max(W0,H0)),w=Math.max(1,Math.round(W0*s)),h=Math.max(1,Math.round(H0*s));cv.width=w;cv.height=h;cx.fillStyle="#fff";cx.fillRect(0,0,w,h);cx.drawImage(bmp,0,0,w,h);
  const blob=await new Promise(r=>cv.toBlob(r,"image/jpeg",q));if(!blob)throw new Error("Compression impossible sur cet appareil");
  if(blob.size<=max){if(bmp.close)bmp.close();return{blob,w,h}}
  if(q>.56)q=Math.round((q-.1)*100)/100;else{side=Math.round(side*.85);q=.8;if(side<400)break}}
 if(bmp.close)bmp.close();throw new Error(`Impossible de réduire cette photo à ${phKo(max)} Ko`)}
async function phPut(id,p,principale){const path=`s${id}/${crypto.randomUUID()}.jpg`;
 try{const up=await sb.storage.from("photos").upload(path,p.blob,{contentType:"image/jpeg",upsert:false});if(up.error)throw up.error;
  const ins=await sb.from("photos").insert({site_id:id,chemin:path,taille_octets:p.blob.size,largeur:p.w,hauteur:p.h,auteur_id:me.id,auteur:nm()}).select("id").single();
  if(ins.error){await sb.from("photos_supprimees").insert({chemin:path});await phVider();throw ins.error}
  if(principale){const r=await sb.rpc("photo_illustration",{p_id:ins.data.id});if(r.error)throw r.error}return null}catch(e){return errMsg(e)}}
async function phSend(id,files,msg){const bad=[];let ok=0;
 for(let i=0;i<files.length;i++){const f=files[i],pre=`Photo ${i+1}/${files.length} : `;
  try{msg.textContent=pre+"compression…";const {blob,w,h}=await phCompress(f,PHMAX);msg.textContent=pre+"envoi…";
   const r=await phPut(id,{blob,w,h},!PHL.length&&i===0);if(r)throw new Error(r);ok++}
  catch(e){bad.push(`${f.name||"photo"} : ${errMsg(e)}`)}}
 return{ok,bad}}
async function phUpload(inp){const fs=[...inp.files];inp.value="";if(!fs.length||!PHC)return;const o=PHC.o,room=PHN-PHL.length,sel=fs.slice(0,Math.max(room,0));
 const r=await phSend(o.id,sel,$("phm"));await phRender(o);const n=$("phm");if(!n)return;n.style.color=r.bad.length?"":"var(--ok)";
 n.textContent=(r.ok?`${r.ok} photo(s) ajoutée(s). `:"")+(fs.length>sel.length?`${fs.length-sel.length} ignorée(s) (maximum ${PHN} par site). `:"")+r.bad.join(" · ")}
// photos en attente dans la fenêtre de modification (envoyées à l'enregistrement du site)
function phStageClear(){PHST.forEach(p=>URL.revokeObjectURL(p.url));PHST=[];phStageRender()}
function phStageRender(){const z=$("ed_ph");if(!z)return;if(!PH()||!canEd()){z.innerHTML="";return}
 z.innerHTML=(PHST.length?`<h3 style="margin:0">Photos à envoyer (${PHST.length})</h3><div class="phg">${PHST.map((p,i)=>`<div class="phw"><button type="button" class="ph" data-ph="${i}" data-pz="s" aria-label="Agrandir la photo ${i+1}"><img src="${p.url}" alt="Photo ${i+1}"></button><button type="button" class="ic phx" data-phx="${i}" title="Retirer cette photo" aria-label="Retirer la photo ${i+1}">${TRASH}</button></div>`).join("")}</div>
  <label class="ck"><input type="checkbox" id="ed_pi"${ED_ONSITE||!ED_NPH?" checked":""}> Utiliser la première comme photo d'illustration du site</label>`:"")
 +(PHST.length+ED_NPH<PHN?`<label class="phadd">📷 Prendre une photo<input type="file" id="edphf" accept="image/*" capture="environment"></label>`:`<p class="meta">Maximum ${PHN} photos par site.</p>`)+`<p class="msg" id="edphm"></p>`}
async function phStagePick(inp){const fs=[...inp.files];inp.value="";if(!fs.length)return;const m=$("edphm");
 for(const f of fs.slice(0,Math.max(0,PHN-ED_NPH-PHST.length))){if(m)m.textContent="Compression de la photo…";
  try{const {blob,w,h}=await phCompress(f,PHMAX);PHST.push({blob,w,h,url:URL.createObjectURL(blob),name:f.name||"photo",taille_octets:blob.size,auteur:nm(),created_at:new Date().toISOString()})}catch(e){if(m)m.textContent=errMsg(e);return}}
 phStageRender()}
function phOpen(i,z){PHZ=z||"o";PHS=PHZ==="s"?PHST:PHL;PHI=i;phShow();$("dPh").showModal()}
function phShow(){const p=PHS[PHI];if(!p)return;$("phimg").src=p.url||phU(p);$("phimg").alt=`Photo ${PHI+1} sur ${PHS.length}`;$("phinfo").textContent=`${PHZ==="s"?"Photo à envoyer":p.principale?"Photo d'illustration":"Photo"} ${PHI+1}/${PHS.length} · ${p.auteur||"—"} · ${tlTime(p.created_at)} · ${phKo(p.taille_octets)} Ko`;$("php").disabled=PHI===0;$("phn").disabled=PHI>=PHS.length-1;
 $("phd").classList.toggle("hide",!(PHZ==="s"||(PHZ==="o"&&canEd()&&phCanDel(p))));$("phi").classList.toggle("hide",!(PHZ==="o"&&canEd()&&!p.principale))}
$("php").onclick=()=>{if(PHI>0){PHI--;phShow()}};$("phn").onclick=()=>{if(PHI<PHS.length-1){PHI++;phShow()}};
$("phi").onclick=async()=>{const p=PHS[PHI];const {error}=await sb.rpc("photo_illustration",{p_id:p.id});if(error){alert(errMsg(error));return}$("dPh").close();if(PHC)await phRender(PHC.o);render()};
$("phd").onclick=async()=>{const p=PHS[PHI];if(PHZ==="s"){if(p){URL.revokeObjectURL(p.url);PHST.splice(PHI,1)}$("dPh").close();phStageRender();return}
 if(!PHC||!p||!confirm("Supprimer définitivement cette photo ?"))return;const {data,error}=await sb.from("photos").delete().eq("id",p.id).select("id");
 if(error){alert(errMsg(error));return}if(!data||!data.length){alert("Suppression non autorisée.");return}await phVider();$("dPh").close();await phRender(PHC.o)};
async function phVider(){if(!PH())return;try{for(let g=0;g<20;g++){const {data}=await sb.from("photos_supprimees").select("chemin").limit(100);if(!data||!data.length)return;const ch=data.map(x=>x.chemin),r=await sb.storage.from("photos").remove(ch);if(r.error)return;await sb.from("photos_supprimees").delete().in("chemin",ch)}}catch(_){}}
document.addEventListener("click",e=>{const b=e.target.closest("[data-ph]");if(b){phOpen(+b.dataset.ph,b.dataset.pz);return}const x=e.target.closest("[data-phx]");if(x){const i=+x.dataset.phx;URL.revokeObjectURL(PHST[i].url);PHST.splice(i,1);phStageRender()}});
document.addEventListener("change",e=>{if(e.target.id==="phf")phUpload(e.target);else if(e.target.id==="edphf")phStagePick(e.target)});
$("phko").oninput=()=>{const k=+$("phko").value;$("phinfo2").textContent=k>0?`= ${(k*1024).toLocaleString("fr-FR")} octets`:""};
$("phsave").onclick=async()=>{const k=Math.round(+$("phko").value),m=$("phmsg");m.style.color="";
 if(!(k>=50&&k<=2048)){m.textContent="Indiquez une valeur entre 50 et 2 048 Ko.";return}
 const {error}=await sb.from("parametres").upsert({cle:"photo_max_octets",valeur:String(k*1024)});if(error){m.textContent=errMsg(error);return}
 PHMAX=k*1024;m.style.color="var(--ok)";m.textContent=`Enregistré : ${k} Ko par photo. S'applique aux prochaines photos.`};

// ===== DÉMARRAGE =====
async function start(){
 const {data}=await sb.auth.getSession(); if(!data.session)return;if(INVITE)$("dPw").showModal();
 const p=await sb.from("profiles").select("*").eq("id",data.session.user.id).single(); me=p.data;if(p.error||!me){alert((p.error&&/permission denied|schema cache/i.test(p.error.message||"")?"Accès refusé à la base de données : les droits d'accès aux tables ne sont pas configurés (exécuter le script SQL complet). ":"")+"Profil introuvable : contactez l'administrateur.");await sb.auth.signOut();return}
 $("login").classList.add("hide");$("app").classList.remove("hide");$("hd").classList.remove("hide");
 $("who").textContent=`${me.prenom||""} ${me.nom||""} · ${ROLES[me.role]||me.role}`;
 $("adm").classList.toggle("hide",!staff());document.body.classList.toggle("nadm",me.role!=="admin");
 if(!me.actif){$("pending").classList.remove("hide");return}sb.rpc("marquer_connexion").then(()=>{},()=>{});
 $("sug").classList.remove("hide");sugAlert();$("tabd").classList.toggle("hide",!staff());
 $("tabs").classList.remove("hide");$("flt").classList.remove("hide");$("new").classList.toggle("hide",!canEd());
 await phInit();await load();
 const h=location.hash.match(/^#site-(\d+)$/);if(h)openFi(+h[1]);
}
async function load(){
 const ty=await sb.from("typologies").select("*").order("ordre");TYPO=ty.error?[]:ty.data||[];
 const s=await allRows("sites","nom");if(s.error){alert("Erreur de chargement : "+errMsg(s.error));return}sites=s.data;
 if(PH()){const ph=await sb.from("photos").select("site_id").order("site_id");NPH={};(ph.data||[]).forEach(x=>NPH[x.site_id]=(NPH[x.site_id]||0)+1)}
 await deLoad();fillFilters();render();if(CUR&&$("fdes"))deFiche(CUR);
}
let NPH={};
$("rfr").onclick=load;

// ===== FILTRES, LISTE, CARTE =====
// Filtres à choix multiples : une liste de cases à cocher ; rien de coché = pas de filtre
const MSALL={f_p:"Ville et Métropole",f_c:"Toutes",f_v:"Tous (hors révoqués)",f_e:"Tous",f_t:"Toutes",f_qu:"Tous"},MSLAB={};
function msFill(id,items){const keep=new Set(msVals(id));MSLAB[id]=Object.fromEntries(items);
 $(id).querySelector(".msl").innerHTML=items.map(([v,l])=>`<label class="ck"><input type="checkbox" value="${esc(v)}"${keep.has(v)?" checked":""}> ${esc(l)}</label>`).join("")+'<button type="button" class="lnk msx">Tout décocher</button>';msSum(id)}
const msVals=id=>[...$(id).querySelectorAll(".msl input:checked")].map(i=>i.value);
function msSum(id){const v=msVals(id);$(id+"_s").textContent=!v.length?MSALL[id]:v.length===1?MSLAB[id][v[0]]:`${v.length} sélectionnés`;$(id).classList.toggle("on",!!v.length)}
["f_p","f_c","f_v","f_e","f_t","f_qu"].forEach(id=>{const d=$(id);d.addEventListener("change",()=>{msSum(id);render()});d.addEventListener("click",e=>{if(e.target.closest(".msx")){d.querySelectorAll(".msl input").forEach(i=>i.checked=false);msSum(id);render()}})});
document.addEventListener("click",e=>document.querySelectorAll("details.ms[open]").forEach(d=>{if(!d.contains(e.target))d.open=false}));
document.addEventListener("keydown",e=>{if(e.key==="Escape")document.querySelectorAll("details.ms[open]").forEach(d=>{d.open=false;d.querySelector("summary").focus()})});
msFill("f_v",[["non","À vérifier"],["oui","Vérifiés"],["gps","Sans coordonnées GPS"],["prov","À créer dans AS-Tech"],["rev","Révoqués"]]);msFill("f_e",[["oui","ERP"],["non","Non ERP"]]);
const QUARTIERS=["Centre","Croix d'Argent","Les Cévennes","Hôpitaux-Facultés","Mosson","Port Marianne","Prés d'Arènes"];msFill("f_qu",[...QUARTIERS.map(q=>[q,q]),["-","Hors Montpellier ou sans position"]]);
function fillFilters(){
 msFill("f_p",Object.entries(SPROP));msFill("f_c",Object.entries(SCAT));
 const com=[...new Set(sites.map(s=>s.commune).filter(Boolean))].sort((a,b)=>a.localeCompare(b,"fr"));
 $("dlCom").innerHTML=com.map(c=>`<option value="${esc(c)}">`).join("");
 $("dlPar").innerHTML=[...new Set(sites.map(s=>s.parent).filter(Boolean))].sort((a,b)=>a.localeCompare(b,"fr")).map(c=>`<option value="${esc(c)}">`).join("");
 const dl=(id,k)=>$(id).innerHTML=[...new Set(sites.map(s=>s[k]).filter(Boolean))].sort().map(c=>`<option value="${esc(c)}">`).join("");
 const hl=[...new Set(sites.map(s=>s.typologie).filter(c=>c&&!TYPO.some(t=>t.code===c)))].sort();
 msFill("f_t",[...TYPO.map(t=>[t.code,t.designation]),...hl.map(c=>[c,c+" (hors liste)"]),["-","Sans typologie"]])}
$("f_q").addEventListener("input",render);
function filtered(){const q=norm($("f_q").value),QU=msVals("f_qu"),T=msVals("f_t"),E=msVals("f_e"),P=msVals("f_p"),C=msVals("f_c"),V=msVals("f_v");
 // Vérification : les choix cochés s'additionnent (« ou ») ; les révoqués n'apparaissent que si « Révoqués » est coché
 const vok=s=>!V.length?s.actif!==false:V.some(v=>v==="rev"?s.actif===false:s.actif!==false&&(v==="oui"?!!s.verifie_le:v==="non"?!s.verifie_le:v==="prov"?isProv(s.code):!hasGeo(s)));
 let r=sites.filter(vok).filter(s=>(!P.length||P.some(p=>p==="-"?!s.proprietaire:s.proprietaire===p))&&(!T.length||T.some(t=>t==="-"?!s.typologie:s.typologie===t))&&(!C.length||C.includes(s.categorie_site))
  &&(!E.length||E.some(e=>(e==="oui")===!!s.erp))&&(!QU.length||QU.some(x=>x==="-"?!s.quartier:s.quartier===x))
  &&(!q||norm([s.nom,s.nom_court,s.code,s.numero,s.adresse,s.commune,s.quartier,s.ref_cadastrale,s.typologie,tlab(s.typologie),SCAT[s.categorie_site]].join(" ")).includes(q)));
 r.forEach(s=>s._d=POS&&hasGeo(s)?km(POS,[+s.latitude,+s.longitude]):Infinity);
 const k=SORT.k,d=SORT.d,val=s=>k==="erp"?(s.erp?"0":"1"):k==="dist"?s._d:k==="cat"?SCAT[s.categorie_site]||"":k==="verif"?s.verifie_le||"":String(s[k]??"");
 return r.sort((a,b)=>{const x=val(a),y=val(b);return (typeof x==="number"?x-y:String(x).localeCompare(String(y),"fr",{numeric:true}))*d})}
const COLS=[["code","Code"],["nom","Site"],["proprietaire","Gestion"],["cat","Catégorie"],["secteur","Secteur"],["commune","Ville"],["erp","ERP"],["gps","GPS",1],["verif","Vérifié sur place"],["ph","Photos",1]];
function render(){if(!me)return;const LS=filtered();
 $("f_n").textContent=`${LS.length} / ${sites.length} site(s)`;
 const cols=POS?[...COLS,["dist","Distance"]]:COLS;
 $("lhr").innerHTML=cols.map(([k,l,ns])=>ns?`<th>${l}</th>`:`<th aria-sort="${SORT.k===k?(SORT.d>0?"ascending":"descending"):"none"}"><button class="hb" data-s="${k}">${l}${SORT.k===k?(SORT.d>0?" ▲":" ▼"):""}</button></th>`).join("");
 $("lrows").innerHTML=LS.map(s=>`<tr class="c" data-id="${s.id}">
  <td class="nw" data-k="code">${esc(s.code||"")}${isProv(s.code)?' <span class="tag s-att" title="Code provisoire, en attente du code AS-Tech">provisoire</span>':""}</td><td data-k="nom"><span class="dot" style="background:${colOf(s)}"></span><b>${esc(s.nom)}</b></td>
  <td data-k="prop">${esc(SPROP[s.proprietaire]||"")}</td><td data-k="cat">${esc(SCAT[s.categorie_site]||"")}</td><td data-k="sec">${esc(SSEC[s.secteur]||"")}</td><td data-k="com">${esc(s.commune||"")}</td><td data-k="erp">${s.erp?"ERP":""}</td>
  <td class="nw" data-k="gps">${hasGeo(s)?s.gps_source?`<span class="s-att" title="Position proposée (${GSRC[s.gps_source]}), à confirmer sur place">≈ proposée</span>`:`<span class="on">✓</span>${s.gps_precision?` ±${s.gps_precision} m`:""}`:'<span class="off">À relever</span>'}</td>
  <td class="nw" data-k="verif">${s.actif===false?`<span class="s-att">Révoqué</span>${s.motif_revocation?" – "+esc(motifTxt(s)):""}`:s.verifie_le?dDay(s.verifie_le):'<span class="s-att">À vérifier</span>'}</td><td data-k="ph">${NPH[s.id]||""}</td>
  ${POS?`<td class="nw" data-k="dist">${isFinite(s._d)?s._d.toFixed(1).replace(".",",")+" km":""}</td>`:""}</tr>`).join("");
 $("lempty").classList.toggle("hide",!!LS.length);
 $("lv").classList.toggle("hide",tab!=="l"||!$("ad").classList.contains("hide"));$("dv").classList.toggle("hide",tab!=="d"||!$("ad").classList.contains("hide"));$("mv").classList.toggle("hide",tab!=="m"||!$("ad").classList.contains("hide"));
 if(tab==="m")drawMap(LS)}
$("lhr").onclick=e=>{const b=e.target.closest("[data-s]");if(!b)return;const k=b.dataset.s;SORT=SORT.k===k?{k,d:-SORT.d}:{k,d:1};render()};
$("lrows").onclick=e=>{const r=e.target.closest("tr[data-id]");if(r)openFi(+r.dataset.id)};
function setTab(t){if(t==="d"&&!staff())t="m";tab=t;$("ad").classList.add("hide");$("adm").title="Paramètres";$("flt").classList.toggle("hide",t==="d");["l","m","d"].forEach(k=>$("tab"+k).classList.toggle("on",t===k));render();if(t==="m"&&MAP)setTimeout(()=>MAP.invalidateSize(),50);if(t==="d"){deStats();dcDraw()}}
$("tabl").onclick=()=>setTab("l");$("tabm").onclick=()=>setTab("m");$("tabd").onclick=()=>setTab("d");
function legende(){$("leg").innerHTML=Object.entries(SCAT).map(([k,v])=>`<span><span class="dot" style="background:${CCOL[k]}"></span>${v}</span>`).join("")+(AFF==="etat"?`<span><b style="font-size:16px;line-height:1">?</b>&nbsp;à vérifier</span><span><b style="font-size:16px;line-height:1">!</b>&nbsp;créé ou déplacé, à vérifier</span>`:"")}
// carte : Leaflet (lib/leaflet), fonds OpenStreetMap et photo aérienne IGN
let MAP=null,MLAY=null,MEMK=null,FIT=false;
const LOK=()=>typeof L!=="undefined"&&L.map;
const warnIcon=(c,z)=>{const H=Math.round(Math.min(52,Math.max(30,30+((z||14)-12)*4))),W=Math.round(H/3); // « ! » fin, angles droits, plus grand en zoomant
 return L.divIcon({className:"",iconSize:[W,H],iconAnchor:[W/2,H],popupAnchor:[0,-H+4],html:`<svg class="excl" width="${W}" height="${H}" viewBox="0 0 10 30" preserveAspectRatio="none" aria-hidden="true"><path d="M2.5 1h5v19h-5zM2.5 23h5v5h-5z" fill="${c}" stroke="#fff" stroke-width="1.5" vector-effect="non-scaling-stroke"/></svg>`})};
const qIcon=(c,z)=>{const H=Math.round(Math.min(52,Math.max(30,30+((z||14)-12)*4))),W=Math.round(H*.55); // « ? » même style que le « ! »
 return L.divIcon({className:"",iconSize:[W,H],iconAnchor:[W/2,H],popupAnchor:[0,-H+4],html:`<svg class="excl" width="${W}" height="${H}" viewBox="0 0 16 30" preserveAspectRatio="none" aria-hidden="true"><path d="M3.2 9.5A4.8 4.8 0 1 1 10.6 13.6C8.9 14.7 8 15.6 8 17.6V20.5" fill="none" stroke="#fff" stroke-width="6.2"/><path d="M5.5 23h5v5h-5z" fill="${c}" stroke="#fff" stroke-width="1.5"/><path d="M3.2 9.5A4.8 4.8 0 1 1 10.6 13.6C8.9 14.7 8 15.6 8 17.6V20.5" fill="none" stroke="${c}" stroke-width="3.4"/></svg>`})};
// État d'un site sur la carte : vérifié (pastille), créé dans l'appli ou déplacé et pas encore vérifié (« ! »), sinon jamais vérifié (« ? »)
const etat=s=>s.verifie_le?"ok":s.gps_source?"q":(isProv(s.code)||s.gps_releve_le)?"modif":"q";
const GSRC={osm:"OpenStreetMap",adresse:"adresse"};
const pinIcon=(c,big)=>L.divIcon({className:"",iconSize:big?[28,28]:[22,22],iconAnchor:big?[14,28]:[11,22],popupAnchor:[0,-20],html:`<div class="pin" style="background:${c}${big?";width:28px;height:28px":""}"></div>`});
// Fonds de plan : plan OpenStreetMap, plan IGN, vue satellite (photographies aériennes IGN), et cadastre IGN en surimpression.
// Le choix est mémorisé sur l'appareil. Échelle métrique en bas à gauche.
const geopf=(layer,fmt,style)=>`https://data.geopf.fr/wmts?SERVICE=WMTS&REQUEST=GetTile&VERSION=1.0.0&LAYER=${layer}&STYLE=${encodeURIComponent(style||"normal")}&FORMAT=${fmt}&TILEMATRIXSET=PM&TILEMATRIX={z}&TILEROW={y}&TILECOL={x}`;
const memo=(k,v)=>{try{if(v===undefined)return localStorage.getItem(k);localStorage.setItem(k,v)}catch(_){}};
// Quartiers de Montpellier (contours : Montpellier Méditerranée Métropole, data.montpellier3m.fr, licence ODbL)
const QCOL={"Centre":"#d93025","Croix d'Argent":"#e37400","Les Cévennes":"#188038","Hôpitaux-Facultés":"#1a73e8","Mosson":"#9334e6","Port Marianne":"#12b5cb","Prés d'Arènes":"#b06000"};
let QGEO=null;const qGeo=()=>QGEO||(QGEO=fetch("quartiers.json?v=1").then(r=>r.json()).catch(()=>null));
function qCalque(){const g=L.layerGroup();qGeo().then(j=>{if(!j)return;j.features.forEach(f=>{const n=f.properties.name,c=QCOL[n]||"#5f6368",ll=f.geometry.coordinates[0].map(([x,y])=>[y,x]);
  L.polygon(ll,{color:c,weight:2,opacity:.9,fillColor:c,fillOpacity:.07,interactive:false}).addTo(g);
  const cx=ll.reduce((a,p)=>a+p[0],0)/ll.length,cy=ll.reduce((a,p)=>a+p[1],0)/ll.length;
  L.marker([cx,cy],{interactive:false,keyboard:false,icon:L.divIcon({className:"qlab",html:`<span style="color:${c}">${esc(n)}</span>`,iconSize:[0,0]})}).addTo(g)})});return g}
function fonds(m){const o={maxZoom:20,maxNativeZoom:19};
 const base={"Plan":L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png",{...o,attribution:"© OpenStreetMap"}),
  "Plan IGN":L.tileLayer(geopf("GEOGRAPHICALGRIDSYSTEMS.PLANIGNV2","image/png"),{...o,attribution:"© IGN"}),
  "Vue satellite":L.tileLayer(geopf("ORTHOIMAGERY.ORTHOPHOTOS","image/jpeg"),{...o,attribution:"© IGN – photographies aériennes"})};
 const over={"Cadastre":L.tileLayer(geopf("CADASTRALPARCELS.PARCELLAIRE_EXPRESS","image/png","PCI vecteur"),{...o,attribution:"© IGN – cadastre"}),"Quartiers de Montpellier":qCalque()};
 over["Quartiers de Montpellier"].getAttribution=()=>"Quartiers © Montpellier Méditerranée Métropole (ODbL)";
 (base[memo("si_fond")]||base["Plan"]).addTo(m);if(memo("si_cadastre")==="1")over["Cadastre"].addTo(m);if(memo("si_quartiers")==="1")over["Quartiers de Montpellier"].addTo(m);
 L.control.layers(base,over,{collapsed:true}).addTo(m);L.control.scale({imperial:false,maxWidth:140}).addTo(m);
 m.on("baselayerchange",e=>memo("si_fond",e.name));m.on("overlayadd",e=>{if(e.name==="Cadastre")memo("si_cadastre","1");if(e.name==="Quartiers de Montpellier")memo("si_quartiers","1")});m.on("overlayremove",e=>{if(e.name==="Cadastre")memo("si_cadastre","0");if(e.name==="Quartiers de Montpellier")memo("si_quartiers","0")})}
// Équipements au même endroit (moins de SAME mètres les uns des autres, ex. coordonnées identiques) : à tous les zooms,
// écartés en éventail autour de leur position réelle (en spirale au-delà de 8), reliés à elle par un trait fin ;
// chacun reste visible et cliquable. Les équipements simplement voisins se séparent d'eux-mêmes en zoomant.
const SAME=3,MAXDEP=100;let MPTS=[]; // MAXDEP : un repère n'est jamais affiché à plus de 100 m de sa position réelle
function siteMarker(s,ll){const e=etat(s),z=MAP&&MAP.getZoom();return L.marker(ll,{icon:e==="ok"||AFF!=="etat"?pinIcon(colOf(s)):e==="modif"?warnIcon(colOf(s),z):qIcon(colOf(s),z),title:s.nom+(e==="ok"?"":e==="modif"?" (créé ou déplacé, à vérifier)":" (à vérifier)")}).bindPopup(`<b>${esc(s.nom)}</b><br>${esc([SCAT[s.categorie_site],s.commune].filter(Boolean).join(" · "))}<br><button type="button" data-fi="${s.id}" style="margin-top:6px">Ouvrir la fiche</button>`)}
function fan(n){if(n<=8){const R=Math.max(24,n*6);return [...Array(n)].map((_,i)=>{const t=2*Math.PI*i/n-Math.PI/2;return L.point(R*Math.cos(t),R*Math.sin(t))})}
 const out=[];let leg=22,ang=0;for(let i=0;i<n;i++){ang+=26/leg+i*0.0005;out.push(L.point(leg*Math.cos(ang),leg*Math.sin(ang)));leg+=2*Math.PI*4.5/ang}return out}
// Affichage de la carte (bouton en bas à droite, choix mémorisé) : « etat » = « ? », « ! » et pastilles ; « pins » = pastilles seules ;
// « groupes » = pastilles regroupées en bulles numérotées selon le zoom (en dessous de GRPZ), toucher une bulle zoome dessus
const AFFS={pins:["Pastilles seules","Pastilles seules, sans « ? » ni « ! »"],etat:["État de vérification","« ? » à vérifier, « ! » créé ou déplacé, pastille vérifié"],groupes:["Regroupés","Pastilles regroupées selon le niveau de zoom"]};
let AFF=AFFS[memo("carteAffichage")]?memo("carteAffichage"):"etat";const GRPZ=17,GRPX=46;legende();
const grpIcon=n=>{const d=n<10?32:n<100?38:44;return L.divIcon({className:"",iconSize:[d,d],iconAnchor:[d/2,d/2],html:`<div class="grp" style="width:${d}px;height:${d}px">${n}</div>`})};
function setAff(m){AFF=m;memo("carteAffichage",m);legende();document.querySelectorAll(".affctl button").forEach(b=>{const on=b.dataset.aff===m;b.classList.toggle("on",on);b.setAttribute("aria-pressed",on)});placeMarkers()}
function affCtl(m){const C=L.Control.extend({options:{position:"bottomright"},onAdd(){const d=L.DomUtil.create("div","leaflet-bar affctl");d.setAttribute("role","group");d.setAttribute("aria-label","Affichage des équipements");
 const ic={pins:'<svg width="16" height="20" viewBox="0 0 24 30" aria-hidden="true"><path d="M12 1C6 1 1.5 5.4 1.5 11c0 7.3 10.5 18 10.5 18s10.5-10.7 10.5-18C22.5 5.4 18 1 12 1z" fill="currentColor"/><circle cx="12" cy="11" r="4" fill="#fff"/></svg>',etat:'<b style="font-size:15px">?!</b>',groupes:'<svg width="22" height="20" viewBox="0 0 22 20" aria-hidden="true"><circle cx="7" cy="8" r="6" fill="currentColor"/><circle cx="15.5" cy="12.5" r="6" fill="currentColor" stroke="#fff" stroke-width="1.5"/><text x="15.5" y="16" font-size="9" font-weight="700" text-anchor="middle" fill="#fff">3</text></svg>'};
 d.innerHTML=Object.entries(AFFS).map(([k,[t,l]])=>`<button type="button" data-aff="${k}" title="${l}" aria-label="${t}" aria-pressed="${k===AFF}" class="${k===AFF?"on":""}">${ic[k]}</button>`).join("");
 L.DomEvent.disableClickPropagation(d);d.onclick=e=>{const b=e.target.closest("[data-aff]");if(b)setAff(b.dataset.aff)};return d}});new C().addTo(m)}
function placeMarkers(){if(!MAP)return;MLAY.clearLayers();const z=MAP.getZoom(),pts=MPTS.map(s=>({s,ll:L.latLng(+s.latitude,+s.longitude)}));pts.forEach(p=>p.px=MAP.project(p.ll,z));
 if(AFF==="groupes"&&z<GRPZ){const used=new Set();
  pts.forEach((p,i)=>{if(used.has(i))return;const g=[p];used.add(i);pts.forEach((q,j)=>{if(!used.has(j)&&p.px.distanceTo(q.px)<GRPX){g.push(q);used.add(j)}});
   if(g.length===1){siteMarker(p.s,p.ll).addTo(MLAY);return}
   const c=L.point(g.reduce((a,x)=>a+x.px.x,0)/g.length,g.reduce((a,x)=>a+x.px.y,0)/g.length),cll=MAP.unproject(c,z),b=L.latLngBounds(g.map(x=>x.ll));
   L.marker(cll,{icon:grpIcon(g.length),title:`${g.length} équipements : touchez pour zoomer`}).on("click",()=>{const s=b.getNorthEast().distanceTo(b.getSouthWest());if(s<30)MAP.setView(cll,GRPZ);else MAP.fitBounds(b,{padding:[40,40],maxZoom:GRPZ})}).addTo(MLAY)});return}
 const used=new Set(),groups=[];
 pts.forEach((p,i)=>{if(used.has(i))return;const g=[p];used.add(i);pts.forEach((q,j)=>{if(!used.has(j)&&p.ll.distanceTo(q.ll)<SAME){g.push(q);used.add(j)}});groups.push(g)});
 groups.forEach(g=>{if(g.length===1){siteMarker(g[0].s,g[0].ll).addTo(MLAY);return}
  const c=L.point(g.reduce((a,p)=>a+p.px.x,0)/g.length,g.reduce((a,p)=>a+p.px.y,0)/g.length),cll=MAP.unproject(c,z);let off=fan(g.length);
  {const mpp=156543.03392*Math.cos(cll.lat*Math.PI/180)/Math.pow(2,z),maxPx=MAXDEP/mpp,big=Math.max(...off.map(o=>Math.hypot(o.x,o.y)));if(big>maxPx)off=off.map(o=>o.multiplyBy(maxPx/big))}
  g.sort((a,b)=>String(a.s.nom).localeCompare(String(b.s.nom),"fr",{numeric:true})).forEach((p,i)=>{const ll=MAP.unproject(c.add(off[i]),z);
   L.polyline([p.ll,ll],{color:"#5f6368",weight:1,opacity:.7,interactive:false}).addTo(MLAY);siteMarker(p.s,ll).addTo(MLAY)});
  L.circleMarker(cll,{radius:2.5,color:"#5f6368",weight:1,fillColor:"#fff",fillOpacity:1,interactive:false}).addTo(MLAY)})}
function drawMap(list){if(!LOK()){$("map").innerHTML='<div class="nomap">La carte n\'est pas disponible : déposez la bibliothèque Leaflet dans le dossier <b>lib/leaflet/</b> (voir LISEZ-MOI.txt).</div>';return}
 if(!MAP){MAP=L.map("map",{tapHold:true}).setView(CENTRE,ZOOM);fonds(MAP);MLAY=L.layerGroup().addTo(MAP);affCtl(MAP);MAP.on("zoomend",placeMarkers);
  // appui long sur téléphone (clic droit sur ordinateur) : proposer de créer un équipement à cet endroit
  MAP.on("click",e=>{if(SIMP)simPoint(e.latlng)});
  MAP.on("contextmenu",e=>{if(SIMP)return;if(!canEd())return;const ll=e.latlng;
   L.popup({className:"lpop"}).setLatLng(ll).setContent(`<div class="meta" style="margin:0 0 6px">${ll.lat.toFixed(6)}, ${ll.lng.toFixed(6)}</div><button type="button" data-newat="${ll.lat},${ll.lng}">＋ Créer un équipement ici</button>`).openOn(MAP)});
  MAP.on("popupopen",e=>{const el=e.popup.getElement(),b=el.querySelector("[data-fi]"),n=el.querySelector("[data-newat]");if(b)b.onclick=()=>openFi(+b.dataset.fi);
   if(n)n.onclick=()=>{MAP.closePopup();const [la,lo]=n.dataset.newat.split(",").map(Number);nwOpen([la,lo])}})}
 MPTS=list.filter(hasGeo);const g=MPTS.map(s=>[+s.latitude,+s.longitude]);
 setTimeout(()=>{MAP.invalidateSize();if(!FIT&&g.length){FIT=true;const q=(a,f)=>{const s=[...a].sort((x,y)=>x-y);return s[Math.min(s.length-1,Math.max(0,Math.round(f*(s.length-1))))]};
  const la=g.map(x=>x[0]),lo=g.map(x=>x[1]);MAP.fitBounds([[q(la,.05),q(lo,.05)],[q(la,.95),q(lo,.95)]],{padding:[10,10],maxZoom:15})}placeMarkers()},30)}
$("near").onclick=()=>{if(!navigator.geolocation){alert("Géolocalisation indisponible sur cet appareil.");return}$("f_n").textContent="Recherche de votre position…";
 navigator.geolocation.getCurrentPosition(p=>{POS=[p.coords.latitude,p.coords.longitude];SORT={k:"dist",d:1};render();
  if(LOK()&&MAP){if(MEMK)MAP.removeLayer(MEMK);MEMK=L.circleMarker(POS,{radius:8,color:"#fff",weight:3,fillColor:"#1a73e8",fillOpacity:1}).addTo(MAP).bindTooltip("Vous êtes ici");MAP.setView(POS,14)}},
  ()=>{alert("Position refusée ou introuvable. Autorisez la localisation pour ce site dans le navigateur.");render()},{enableHighAccuracy:true,timeout:15000})};

// ===== FICHE D'UN SITE =====
let CUR=null;
function openFi(id){const s=sites.find(x=>x.id===id);if(!s)return;CUR=s;history.replaceState(null,"","#site-"+s.id);
 const row=(k,v)=>v!=null&&v!==""?`<dt>${k}</dt><dd>${esc(v)}</dd>`:"";
 const dest=hasGeo(s)?`${+s.latitude},${+s.longitude}`:encodeURIComponent([s.numero,s.adresse,s.code_postal,s.commune].filter(Boolean).join(" "));
 $("fbody").innerHTML=`<button type="button" class="sec ic xc" id="fiX" title="Fermer" aria-label="Fermer">✕</button>
  <div class="dh"><div><h2 style="padding-right:38px">${esc(s.nom)}</h2><p class="meta" style="margin-top:2px"><span class="dot" style="background:${colOf(s)}"></span>${esc([SPROP[s.proprietaire],SCAT[s.categorie_site],s.secteur?"Secteur "+SSEC[s.secteur]:""].filter(Boolean).join(" · "))}${s.actif===false?' · <span class="off">désactivé</span>':""}</p></div></div>
  <div id="phill"></div>
  ${s.actif===false?`<div class="verif rev"><b>Équipement révoqué</b> : ${esc(motifTxt(s)||"motif non renseigné")}${s.revoque_le?`, le ${dDay(s.revoque_le)}`:""}${s.revoque_par_nom?" par "+esc(s.revoque_par_nom):""}. Il n'est plus visible dans l'inventaire.</div>`:""}
  <div class="verif${s.verifie_le?"":" no"}">${s.verifie_le?`Vérifié sur place le <b>${dDay(s.verifie_le)}</b>${s.verifie_par_nom?" par "+esc(s.verifie_par_nom):""}`:"<b>Jamais vérifié sur place.</b>"}</div>
  <dl class="fi">${isProv(s.code)?`<dt>Code</dt><dd>${esc(s.code)} <span class="tag s-att">provisoire</span> en attente du code attribué dans AS-Tech</dd>`:row("Code AS-Tech",s.code)}${row("Adresse",[[s.numero,s.adresse].filter(Boolean).join(" "),s.commune].filter(Boolean).join(", "))}${s.quartier?row("Quartier",s.quartier):""}
  ${row("Nom court",s.nom_court)}${me.role==="admin"?row("Parent",s.parent):""}${row("Référence cadastrale",s.ref_cadastrale)}${row("Typologie AS-Tech",tlab(s.typologie))}<dt>ERP</dt><dd>${s.erp?"Oui":"Non"}</dd>
  ${row("Coordonnées GPS",hasGeo(s)?`${(+s.latitude).toFixed(6)}, ${(+s.longitude).toFixed(6)}${s.gps_source?` – position proposée (${GSRC[s.gps_source]}), à confirmer sur place`:""}${s.gps_precision?` (±${s.gps_precision} m${s.gps_releve_le?", relevé le "+dDay(s.gps_releve_le):""})`:""}`:"")}
  ${row("Notes",s.notes)}
  ${row("Dernière modification",s.updated_at?tlTime(s.updated_at)+(s.maj_par_nom?" par "+s.maj_par_nom:""):"")}</dl>
  ${hasGeo(s)?"":'<p class="meta off">Ce site n\'est pas encore localisé.</p>'}
  ${PH()?'<div id="phz"></div>':""}
  <div id="fdes"></div>
  <div class="btns">${s.actif===false?(staff()?'<button id="fiR">Rétablir l\'équipement</button>':""):canEd()?'<button class="cta" id="fiS">📍 Mettre à jour sur place</button><button id="fiE">Modifier</button><button class="sec" id="fiD">Créer des équipements similaires</button><button class="sec danger" id="fiV">Révoquer…</button>':canNc()?'<button id="fiE">Modifier le nom court</button>':""}
  <a class="btn sec" target="_blank" rel="noopener noreferrer" href="https://www.google.com/maps/dir/?api=1&destination=${dest}">Itinéraire</a>
  ${hasGeo(s)?`<a class="btn sec" target="_blank" rel="noopener noreferrer" href="https://waze.com/ul?ll=${dest}&navigate=yes">Waze</a><button class="sec" id="fiC">Copier le lien de la fiche</button>`:""}</div>`;
 $("fiX").onclick=()=>$("dFi").close();
 if($("fiS"))$("fiS").onclick=()=>openEd(s,true);if($("fiV"))$("fiV").onclick=()=>openRv(s);if($("fiD"))$("fiD").onclick=()=>openSim(s);if($("fiR"))$("fiR").onclick=()=>retablir(s);if($("fiE"))$("fiE").onclick=()=>openEd(s,false);deFiche(s);
 if($("fiC"))$("fiC").onclick=()=>navigator.clipboard.writeText(location.href).then(()=>{$("fiC").textContent="Lien copié"},()=>prompt("Lien de la fiche :",location.href));
 if(!$("dFi").open)$("dFi").showModal();phRender(s)}
$("dFi").addEventListener("close",()=>{CUR=null;history.replaceState(null,"",location.pathname+location.search)});

// ===== CRÉATION / MODIFICATION (relevé GPS du smartphone, photos) =====
let ED_S=null,ED_ONSITE=false,ED_NPH=0,GPSW=null,GPST=null,GPST2=null,MAPE=null,MKE=null,ED_ACC=null,MAPEO=null;
$("ed_p").innerHTML=opts(SPROP,"—");$("ed_c").innerHTML=opts(SCAT,"—");$("ed_s").innerHTML=opts(SSEC,"—");
const ED_F={ed_n:"nom",ed_nc:"nom_court",ed_pa:"parent",ed_cd:"code",ed_p:"proprietaire",ed_c:"categorie_site",ed_s:"secteur",ed_a:"adresse",ed_v:"commune",ed_nu:"numero",ed_rc:"ref_cadastrale",ed_ty:"typologie",ed_no:"notes",ed_la:"latitude",ed_lo:"longitude"}; // code postal, parent, genre, usage, imputation comptable : en base mais non affichés
function openEd(s,onSite,pre){ED_S=s;ED_ONSITE=!!onSite;ED_NPH=s?(NPH[s.id]||0):0;ED_ACC=s?s.gps_precision:null;$("fEd").reset();$("edmsg").textContent="";$("ed_ok").disabled=false;
 $("edT").textContent=onSite?"Mise à jour sur place":s?"Modifier le site":"Nouveau site";
 $("ed_ty").innerHTML='<option value="">—</option>'+TYPO.map(t=>`<option value="${esc(t.code)}">${esc(t.designation)}</option>`).join("")+(s&&s.typologie&&!TYPO.some(t=>t.code===s.typologie)?`<option value="${esc(s.typologie)}">${esc(s.typologie)} (hors liste)</option>`:"");
 for(const id in ED_F)$(id).value=s&&s[ED_F[id]]!=null?s[ED_F[id]]:"";if(!s)$("ed_p").value="ville";
 $("ed_erp").checked=!!(s&&s.erp);$("ed_erp").disabled=!canEd();$("ed_vf").checked=!!onSite;
 const cptOnly=!canEd();for(const id in ED_F)$(id).disabled=cptOnly;$("ed_rc").disabled=true;$("ed_nc").disabled=!canNc();$("ed_adm").classList.toggle("hide",me.role!=="admin");$("ed_erp").disabled=cptOnly;
 $("ed_cd").disabled=true;$("ed_cd").placeholder=s?"":"Attribué automatiquement (P…)";$("ed_cd").title="Le code n'est pas modifiable"+(!s?" : un code provisoire P… est attribué à la création.":".");
 document.querySelector("#dEd .gps").classList.toggle("hide",cptOnly);$("ed_vf").closest("label").classList.toggle("hide",cptOnly);
 $("ed_gm").textContent="Placez-vous devant l'entrée principale, à l'extérieur, pour une bonne précision.";
 phStageClear();if($("dFi").open)$("dFi").close();$("dEd").showModal();if(!cptOnly){mapEInit();edMk()}
 if(!s&&pre){if(pre.cat)$("ed_c").value=pre.cat;if(pre.pos){setLL(pre.pos[0],pre.pos[1],pre.acc);$("ed_gm").innerHTML=pre.at?"Position du point choisi sur la carte : ajustez-la si besoin.":`Position de votre appareil reprise${pre.acc?` (précision ±${Math.round(pre.acc)} m)`:""} : ajustez-la si besoin.`}}
 if(onSite)gpsStart()}
function mapEInit(){if(!LOK()){$("mapE").innerHTML='<div class="nomap">Carte indisponible (bibliothèque Leaflet absente).</div>';return}
 if(!MAPE){MAPE=L.map("mapE").setView(CENTRE,ZOOM);fonds(MAPE);MAPE.on("click",e=>setLL(e.latlng.lat,e.latlng.lng,null));MAPEO=L.layerGroup().addTo(MAPE);MAPE.on("zoomend",edAutres)}edAutres();setTimeout(()=>MAPE.invalidateSize(),60)}
// Autres équipements affichés sur la carte de la fiche (repère selon leur état) : toucher l'un d'eux place l'équipement au même endroit
function edAutres(){if(!MAPEO)return;MAPEO.clearLayers();const z=MAPE.getZoom(),id=ED_S&&ED_S.id;
 sites.filter(s=>s.actif!==false&&hasGeo(s)&&s.id!==id).forEach(s=>{const e=etat(s),c=colOf(s),ll=[+s.latitude,+s.longitude];
  L.marker(ll,{icon:e==="ok"?pinIcon(c):e==="modif"?warnIcon(c,z):qIcon(c,z),keyboard:false,opacity:.85}).bindTooltip(esc(s.nom),{direction:"top",offset:[0,-24]}).on("click",()=>setLL(ll[0],ll[1],null)).addTo(MAPEO)})}
function edLL(){const la=parseFloat(String($("ed_la").value).replace(",",".")),lo=parseFloat(String($("ed_lo").value).replace(",","."));return isNaN(la)||isNaN(lo)?null:[la,lo]}
function edMk(){if(!MAPE)return;const ll=edLL();if(!ll){if(MKE){MAPE.removeLayer(MKE);MKE=null}MAPE.setView(CENTRE,ZOOM);return}
 if(!MKE){MKE=L.marker(ll,{draggable:true,zIndexOffset:1000,icon:pinIcon("#ea4335",true)}).addTo(MAPE);MKE.on("dragend",e=>{const p=e.target.getLatLng();setLL(p.lat,p.lng,null,true)})}else MKE.setLatLng(ll);MAPE.setView(ll,Math.max(MAPE.getZoom(),17))}
function setLL(la,lo,acc,keepView){$("ed_la").value=la.toFixed(6);$("ed_lo").value=lo.toFixed(6);ED_ACC=acc==null?null:Math.round(acc);if(!keepView)edMk()}
$("ed_la").oninput=$("ed_lo").oninput=()=>{ED_ACC=null;edMk()};
// Relevé GPS : une fenêtre d'attente s'ouvre ; le téléphone est écouté au moins GPSMIN ms (au plus GPSMAX ms sans réponse),
// la mesure la plus précise est retenue, puis le relevé s'arrête : la position ne bouge plus ensuite.
const GPSMIN=2000,GPSMAX=15000;
$("ed_gps").onclick=()=>gpsStart();$("gps_x").onclick=()=>gpsStop(false,true);
function gpsStart(){if(!navigator.geolocation){$("ed_gm").textContent="Géolocalisation indisponible sur cet appareil.";return}
 gpsStop(false);let best=null,n=0;const t0=Date.now();$("gps_m").textContent="Restez immobile quelques secondes…";$("gps_b").style.animation="none";void $("gps_b").offsetWidth;$("gps_b").style.animation="";
 if(!$("dGps").open)$("dGps").showModal();
 const fin=()=>{if(!best)return;gpsStop(false,true);setLL(best.latitude,best.longitude,best.accuracy);const a=Math.round(best.accuracy),cl=a<=15?"good":a>50?"bad":"";
  $("ed_gm").innerHTML=`<span class="acc ${cl}">Précision ±${a} m</span>${a>50?" : faible, sortez du bâtiment puis relevez de nouveau la position.":a<=15?" : bonne.":"."} Position retenue : pensez à « Enregistrer ».`};
 GPSW=navigator.geolocation.watchPosition(p=>{n++;if(!best||p.coords.accuracy<best.accuracy)best=p.coords;$("gps_m").textContent=`Précision ±${Math.round(best.accuracy)} m – stabilisation…`;if(Date.now()-t0>=GPSMIN)fin()},
  err=>{gpsStop(false,true);$("ed_gm").innerHTML=`<span class="acc bad">Position indisponible</span> (${esc(err.message)}). Vérifiez que la localisation est autorisée pour ce site dans le navigateur (HTTPS obligatoire).`},
  {enableHighAccuracy:true,maximumAge:0,timeout:GPSMAX});
 GPST=setTimeout(()=>{if(best)fin()},GPSMIN);GPST2=setTimeout(()=>{if(!best){gpsStop(false,true);$("ed_gm").innerHTML='<span class="acc bad">Position introuvable</span> : sortez du bâtiment et réessayez.'}},GPSMAX)}
function gpsStop(keep,close){if(GPSW!==null)navigator.geolocation.clearWatch(GPSW);GPSW=null;clearTimeout(GPST);clearTimeout(GPST2);if(close&&$("dGps").open)$("dGps").close()}
$("dEd").addEventListener("close",()=>{gpsStop(false,true);phStageClear()});
async function geocode(q){if(!q||q.length<4)return null;try{const r=await fetch("https://api-adresse.data.gouv.fr/search/?limit=1&q="+encodeURIComponent(q));const j=await r.json();const f=j.features&&j.features[0];return f&&f.properties.score>.4?[f.geometry.coordinates[1],f.geometry.coordinates[0]]:null}catch(_){return null}}
$("ed_geo").onclick=async()=>{const r=await geocode([$("ed_nu").value,$("ed_a").value,ED_S&&ED_S.code_postal,$("ed_v").value].filter(Boolean).join(" "));if(r){setLL(r[0],r[1],null);$("ed_gm").textContent="Position calculée depuis l'adresse : vérifiez-la sur la carte (c'est l'adresse, pas forcément l'entrée du site)."}else $("ed_gm").textContent="Adresse introuvable : complétez l'adresse, la commune ou placez le repère sur la carte."};
$("fEd").onsubmit=async e=>{e.preventDefault();const m=$("edmsg");m.style.color="";const p={},num=v=>{v=String(v).trim().replace(",",".");return v===""?null:+v};
 for(const id in ED_F){const v=String($(id).value).trim();p[ED_F[id]]=v===""?null:v}
 ["latitude","longitude"].forEach(k=>p[k]=num(p[k]??""));["fonction_comptable","sous_fonction"].forEach(k=>p[k]=p[k]==null?null:parseInt(p[k],10));
 if(!canEd()){const q={nom_court:p.nom_court};for(const k in p)delete p[k];Object.assign(p,q)}
 else{if(!p.nom||!p.proprietaire||!p.categorie_site){m.textContent="Renseignez la désignation, la gestion et la catégorie.";return}
  if((p.latitude==null)!==(p.longitude==null)||(p.latitude!=null&&(Math.abs(p.latitude)>90||Math.abs(p.longitude)>180))){m.textContent="Coordonnées GPS incomplètes ou invalides.";return}
  const old=ED_S||{};if(p.latitude!==(old.latitude??null)||p.longitude!==(old.longitude??null)||ED_ACC!==(old.gps_precision??null)){p.gps_precision=ED_ACC;p.gps_releve_le=p.latitude!=null?new Date().toISOString():null}
  if($("ed_vf").checked){p.verifie_le=new Date().toISOString();p.verifie_par=me.id;p.verifie_par_nom=nm()}
  p.erp=$("ed_erp").checked}
 delete p.code;delete p.ref_cadastrale;if(me.role!=="admin")delete p.parent;if(!canNc())delete p.nom_court;
 p.maj_par=me.id;p.maj_par_nom=nm();
 $("ed_ok").disabled=true;m.textContent="Enregistrement…";gpsStop(false);
 const {data,error}=await (ED_S?sb.from("sites").update(p).eq("id",ED_S.id).select().single():sb.from("sites").insert(p).select().single());
 if(error){$("ed_ok").disabled=false;m.textContent="Enregistrement impossible : "+errMsg(error);return}
 if(PH()&&PHST.length){const il=$("ed_pi")&&$("ed_pi").checked,bad=[];for(let i=0;i<PHST.length;i++){m.textContent=`Envoi des photos ${i+1}/${PHST.length}…`;const r=await phPut(data.id,PHST[i],il&&i===0);if(r)bad.push(`${PHST[i].name} : ${r}`)}
  if(bad.length)alert("Le site est enregistré, mais des photos n'ont pas pu être ajoutées :\n"+bad.join("\n")+"\nVous pourrez les ajouter depuis la fiche du site.")}
 $("dEd").close();await load();openFi(data.id)};
// ===== CRÉATION EN DEUX ÉTAPES : catégorie, puis équipements existants proches ou sans coordonnées =====
const NWDIST=200;let NW={cat:null,pos:null,acc:null};
$("nwcats").innerHTML=Object.entries(SCAT).map(([k,v])=>`<button type="button" class="sec" data-nc="${k}"><span class="dot" style="background:${CCOL[k]}"></span>${esc(v)}</button>`).join("");
function nwStep(n){$("nw1").classList.toggle("hide",n!==1);$("nw2").classList.toggle("hide",n!==2)}
function nwOpen(at){NW={cat:null,pos:null,acc:null,at:at||null};$("nwat").textContent=at?`Point choisi sur la carte : ${at[0].toFixed(6)}, ${at[1].toFixed(6)}`:"";nwStep(1);$("dNw").showModal()}
$("new").onclick=()=>nwOpen(null);
$("nwback").onclick=()=>nwStep(1);
$("nwcats").onclick=e=>{const b=e.target.closest("[data-nc]");if(!b)return;NW.cat=b.dataset.nc;nwStep(2);$("nwT").textContent=SCAT[NW.cat];
 $("nwinfo").textContent="Recherche de votre position…";$("nwlist").innerHTML="";
 const go=()=>nwList();if(NW.at){NW.pos=NW.at;NW.acc=null;go();return}if(!navigator.geolocation){go();return}
 navigator.geolocation.getCurrentPosition(p=>{NW.pos=[p.coords.latitude,p.coords.longitude];NW.acc=p.coords.accuracy;go()},()=>go(),{enableHighAccuracy:true,timeout:10000,maximumAge:30000})};
function nwList(){const l=sites.filter(s=>s.actif!==false&&s.categorie_site===NW.cat).map(s=>({s,d:NW.pos&&hasGeo(s)?km(NW.pos,[+s.latitude,+s.longitude])*1000:null}))
  .filter(x=>!hasGeo(x.s)||(x.d!=null&&x.d<=NWDIST)).sort((a,b)=>(a.d==null)-(b.d==null)||(a.d??0)-(b.d??0)||String(a.s.nom).localeCompare(String(b.s.nom),"fr"));
 $("nwinfo").innerHTML=(NW.pos?`Équipements « ${esc(SCAT[NW.cat])} » à moins de ${NWDIST} m ${NW.at?"du point choisi sur la carte":"de votre position"}, ou sans coordonnées GPS.`:`Votre position n'est pas disponible : seuls les équipements « ${esc(SCAT[NW.cat])} » sans coordonnées GPS sont proposés.`)
  +(l.length?" S'il s'agit de l'un d'eux, choisissez-le : sa fiche s'ouvre en modification.":"");
 $("nwlist").innerHTML=l.length?l.map(x=>`<button type="button" class="nwit" data-ns="${x.s.id}"><b>${esc(x.s.nom)}</b><span class="meta">${esc([x.s.code,[x.s.numero,x.s.adresse].filter(Boolean).join(" ")].filter(Boolean).join(" · "))}</span><span class="nwd">${x.d!=null?Math.round(x.d)+" m":"sans coordonnées"}</span></button>`).join(""):'<p class="empty">Aucun équipement existant ne correspond : vous pouvez créer la fiche.</p>'}
$("nwlist").onclick=e=>{const b=e.target.closest("[data-ns]");if(!b)return;const s=sites.find(x=>x.id===+b.dataset.ns);$("dNw").close();if(s)openEd(s,false)};
$("nwign").onclick=()=>{$("dNw").close();openEd(null,false,{cat:NW.cat,pos:NW.pos,acc:NW.acc,at:!!NW.at})};

// ===== ÉQUIPEMENTS SIMILAIRES : créer jusqu'à SIMMAX copies d'un équipement, seul le nom change =====
const SIMMAX=10,SIMCOPY=["proprietaire","categorie_site","secteur","numero","adresse","code_postal","commune","ref_cadastrale","genre","usage","typologie","parent","erp","notes"];
let SIM=null,SIMP=null,SIMC=null; // SIMC : noms courts générés // SIMP : placement sur la carte en cours {names,pts,lay}
const simGen=(pat,n,d)=>[...Array(n)].map((_,i)=>pat.includes("{n}")?pat.split("{n}").join(String(d+i)):`${pat} ${d+i}`);
function simNames(){const n=Math.floor(+$("sm_n").value),d=Math.floor(+$("sm_d").value),pat=$("sm_p").value.trim();
 if(!(n>=1&&n<=SIMMAX)||!(d>=0)||!pat)return null;return simGen(pat,n,d)}
function simCourts(){const pc=$("sm_pc").value.trim(),n=Math.floor(+$("sm_n").value),d=Math.floor(+$("sm_d").value);return pc?simGen(pc,n,d).map(x=>x.slice(0,60)):null}
function simPreview(){const l=simNames(),c=l&&simCourts();$("sm_v").innerHTML=l?l.map((x,i)=>`<li>${esc(x)}${c?` <span class="meta">– nom court : ${esc(c[i])}</span>`:""}</li>`).join(""):'<li class="msg">Indiquez un nombre entre 1 et '+SIMMAX+', un numéro de départ et un modèle de nom.</li>';$("sm_ok").disabled=!l}
function openSim(s){SIM=s;const m=String(s.nom).match(/^(.*?)(\d+)\s*$/);
 $("sm_p").value=m?m[1].trimEnd()+" {n}":s.nom+" {n}";$("sm_d").value=m?+m[2]+1:2;$("sm_n").value=1;$("sm_src").textContent=s.nom;
 document.querySelector('input[name="smpos"][value="carte"]').checked=true;document.querySelector('input[name="smpos"][value="meme"]').disabled=!hasGeo(s);
 const mc=String(s.nom_court||"").match(/^(.*?)(\d+)\s*$/);$("sm_pc").value=!s.nom_court?"":mc?mc[1].trimEnd()+" {n}":s.nom_court+" {n}";$("smmsg").textContent="";simPreview();
 if($("dFi").open)$("dFi").close();$("dSim").showModal()}
["sm_n","sm_d","sm_p","sm_pc"].forEach(i=>$(i).addEventListener("input",simPreview));
$("sm_ok").onclick=()=>{const names=simNames();if(!names)return;SIMC=simCourts();const carte=document.querySelector('input[name="smpos"]:checked').value==="carte";
 if(!carte){simCreate(names,names.map(()=>[+SIM.latitude,+SIM.longitude]));return}
 $("dSim").close();setTab("m");SIMP={names,pts:[],lay:L.layerGroup().addTo(MAP)};if(hasGeo(SIM))MAP.setView([+SIM.latitude,+SIM.longitude],Math.max(MAP.getZoom(),18));simBar()};
function simBar(){const b=$("simbar");if(!SIMP){b.classList.add("hide");return}b.classList.remove("hide");
 $("simtxt").innerHTML=`Touchez la carte à l'emplacement de <b>${esc(SIMP.names[SIMP.pts.length])}</b> (${SIMP.pts.length+1} sur ${SIMP.names.length})`}
function simPoint(ll){SIMP.pts.push([ll.lat,ll.lng]);L.marker(ll,{icon:pinIcon("#ea4335",true),title:SIMP.names[SIMP.pts.length-1]}).addTo(SIMP.lay);
 if(SIMP.pts.length<SIMP.names.length){simBar();return}const p=SIMP;simEnd();simCreate(p.names,p.pts)}
function simEnd(){if(SIMP&&SIMP.lay)MAP.removeLayer(SIMP.lay);SIMP=null;simBar()}
$("simx").onclick=simEnd;$("simu").onclick=()=>{if(!SIMP||!SIMP.pts.length)return;SIMP.pts.pop();SIMP.lay.clearLayers();SIMP.pts.forEach((q,i)=>L.marker(q,{icon:pinIcon("#ea4335",true),title:SIMP.names[i]}).addTo(SIMP.lay));simBar()};
async function simCreate(names,pts){if(!confirm(`Créer ${names.length} équipement(s) sur le modèle de « ${SIM.nom} » ?\n\n`+names.join("\n")))return;
 const rows=names.map((nom,i)=>{const r={nom,maj_par:me.id,maj_par_nom:nm()};SIMCOPY.forEach(k=>{if(SIM[k]!==undefined)r[k]=SIM[k]});r.nom_court=SIMC?SIMC[i]:null;r.latitude=pts[i][0];r.longitude=pts[i][1];return r});
 const {data,error}=await sb.from("sites").insert(rows).select("id,code,nom");if(error){alert("Création impossible : "+errMsg(error));return}
 if($("dSim").open)$("dSim").close();await load();setTab("m");
 $("f_n").textContent=`${data.length} équipement(s) créé(s) : ${data.map(d=>d.code).join(", ")}`;alert(`${data.length} équipement(s) créé(s) :\n`+data.map(d=>`${d.code} – ${d.nom}`).join("\n"))}

// ===== RÉVOCATION (l'équipement reste en base mais n'est plus visible) =====
const MREV={non_sportif:"Hors périmètre Pôle Sport",hors_collectivite:"Ni géré ni propriété de la Ville ou de la Métropole",supprime:"Équipement supprimé",doublon:"Doublon"};
const motifTxt=s=>s.motif_revocation==="doublon"&&s.doublon_de?`Doublon de ${s.doublon_de}`:MREV[s.motif_revocation]||"";
// Doublon : l'équipement conservé doit être un autre équipement actif, désigné par son code AS-Tech
const rvCible=c=>{c=(c||"").trim();return c&&sites.find(s=>s.code===c&&s.actif!==false&&s.id!==RV.id)};
function rvDb(){const d=document.querySelector('input[name="rvm"]:checked'),on=!!d&&d.value==="doublon";$("rv_db").classList.toggle("hide",!on);$("rvmsg").textContent="";
 const c=$("rv_dc").value.trim(),t=rvCible(c),n=$("rv_dn");n.style.color=t?"var(--ok)":"";n.textContent=!c?"Saisissez le code de l'équipement qui reste dans l'inventaire.":t?`Équipement conservé : ${t.nom}${t.commune?" – "+t.commune:""}`:c===RV.code?"C'est le code de l'équipement à révoquer.":"Aucun équipement actif avec ce code."}
document.querySelectorAll('input[name="rvm"]').forEach(i=>i.addEventListener("change",rvDb));$("rv_dc").addEventListener("input",rvDb);
let RV=null;
function openRv(s){RV=s;$("rvT").textContent=s.nom;document.querySelectorAll('input[name="rvm"]').forEach(i=>i.checked=false);$("rv_dc").value="";$("rv_db").classList.add("hide");$("rvmsg").textContent="";$("rv_ok").disabled=false;$("dRv").showModal()}
$("rv_ok").onclick=async()=>{const c=document.querySelector('input[name="rvm"]:checked'),m=$("rvmsg");if(!c){m.textContent="Choisissez le motif de la révocation.";return}
 const db=c.value==="doublon"?$("rv_dc").value.trim():null;if(c.value==="doublon"&&!rvCible(db)){m.textContent=db?"Le code doit être celui d'un autre équipement actif de l'inventaire.":"Indiquez le code AS-Tech de l'équipement conservé.";$("rv_dc").focus();return}
 $("rv_ok").disabled=true;const {error}=await sb.from("sites").update({actif:false,motif_revocation:c.value,doublon_de:db,maj_par:me.id,maj_par_nom:nm()}).eq("id",RV.id);
 if(error){$("rv_ok").disabled=false;m.textContent="Révocation impossible : "+errMsg(error);return}
 $("dRv").close();if($("dFi").open)$("dFi").close();await load();if(!$("ad").classList.contains("hide"))loadRevoques()};
async function retablir(s){if(!confirm(`Rétablir « ${s.nom} » ? Il redeviendra visible dans l'inventaire.`))return;
 const {error}=await sb.from("sites").update({actif:true,maj_par:me.id,maj_par_nom:nm()}).eq("id",s.id);if(error){alert("Rétablissement impossible : "+errMsg(error));return}
 if($("dFi").open)$("dFi").close();await load();loadRevoques()}
function loadRevoques(){if(!staff())return;const l=sites.filter(s=>s.actif===false).sort((a,b)=>String(b.revoque_le||"").localeCompare(String(a.revoque_le||"")));
 $("vrows").innerHTML=l.map(s=>`<tr class="c" data-v="${s.id}"><td class="nw">${esc(s.code||"")}</td><td>${esc(s.nom)}</td><td>${esc(motifTxt(s)||"—")}</td><td class="nw">${s.revoque_le?dDay(s.revoque_le):""}</td><td>${esc(s.revoque_par_nom||"")}</td></tr>`).join("")||'<tr><td colspan="5" class="empty">Aucun équipement révoqué.</td></tr>'}
$("vrows").onclick=e=>{const r=e.target.closest("tr[data-v]");if(r)openFi(+r.dataset.v)};

// ===== EXPORT / IMPORT CSV =====
const CSVF=["code","nom","proprietaire","categorie_site","secteur","numero","adresse","code_postal","commune","ref_cadastrale","genre","usage","typologie","parent","erp","latitude","longitude","gps_precision","fonction_comptable","sous_fonction","notes","verifie_le","verifie_par_nom","actif"];
const CSVH={categorie_site:"categorie",verifie_par_nom:"verifie_par",proprietaire:"gestion"};
function parseCSV(txt){txt=txt.replace(/^﻿/,"");const l0=txt.split(/\r?\n/)[0]||"",sep=(l0.match(/;/g)||[]).length>=(l0.match(/,/g)||[]).length?";":",",rows=[];let row=[],cur="",qt=false;
 for(let i=0;i<txt.length;i++){const c=txt[i];if(qt){if(c==='"'){if(txt[i+1]==='"'){cur+='"';i++}else qt=false}else cur+=c}else if(c==='"')qt=true;else if(c===sep){row.push(cur);cur=""}else if(c==="\n"||c==="\r"){if(c==="\r"&&txt[i+1]==="\n")i++;row.push(cur);rows.push(row);row=[];cur=""}else cur+=c}
 if(cur||row.length){row.push(cur);rows.push(row)}const head=(rows.shift()||[]).map(h=>norm(h));
 return rows.filter(r=>r.some(v=>v.trim())).map(r=>Object.fromEntries(head.map((h,i)=>[h,(r[i]??"").trim()])))}
const CATN={gymnase:"gymnase","salle de sports":"salle_sports","salle de sport":"salle_sports",salle_sports:"salle_sports",stade:"stade",stades:"stade",peps:"peps",boulodrome:"boulodrome",piscine:"piscine",piscines:"piscine","tennis de table":"tennis_table",tennis_table:"tennis_table","agres fitness":"agres_fitness",agres:"agres_fitness",agres_fitness:"agres_fitness",basket:"basket","basket-ball":"basket",basketball:"basket",tennis:"tennis",multisports:"multisports","multisports / city-stade":"multisports","city-stade":"multisports","city stade":"multisports",autre:"autre",autres:"autre"};
$("imf").onchange=async e=>{const f=e.target.files[0],m=$("immsg");e.target.value="";if(!f)return;m.style.color="";
 const rows=parseCSV(await f.text());let ins=0,upd=0;const bad=[];
 for(let i=0;i<rows.length;i++){const r=rows[i];m.textContent=`Ligne ${i+1}/${rows.length}…`;const p={};
  if(!r.nom&&r.designation)r.nom=r.designation;if(!r.commune&&r.ville)r.commune=r.ville;if(!r.proprietaire&&r.gestion)r.proprietaire=r.gestion;
  ["code","nom","nom_court","numero","adresse","code_postal","commune","ref_cadastrale","genre","usage","typologie","parent","notes"].forEach(k=>{if(r[k])p[k]=r[k]});
  if(p.typologie){const t=TYPO.find(x=>norm(x.designation)===norm(p.typologie)||norm(x.code)===norm(p.typologie));if(t)p.typologie=t.code}
  if(r.erp)p.erp=["1","vrai","oui","true"].includes(norm(r.erp));
  if(r.proprietaire){const v=norm(r.proprietaire);p.proprietaire=v.startsWith("metro")?"metropole":v.startsWith("ville")?"ville":null;if(!p.proprietaire){bad.push(`ligne ${i+2} : gestion « ${r.proprietaire} » inconnue`);continue}}
  if(r.categorie){p.categorie_site=CATN[norm(r.categorie)];if(!p.categorie_site){bad.push(`ligne ${i+2} : catégorie « ${r.categorie} » inconnue`);continue}}
  if(r.secteur){const v=norm(r.secteur);p.secteur=v==="est"?"est":v==="ouest"?"ouest":null}
  if(r.latitude&&r.longitude){p.latitude=+r.latitude.replace(",",".");p.longitude=+r.longitude.replace(",",".");if(isNaN(p.latitude)||isNaN(p.longitude)){bad.push(`ligne ${i+2} : coordonnées invalides`);continue}}
  if(r.fonction_comptable)p.fonction_comptable=parseInt(r.fonction_comptable,10);if(r.sous_fonction)p.sous_fonction=parseInt(r.sous_fonction,10);
  const ex=p.code&&sites.find(s=>s.code===p.code);p.maj_par=me.id;p.maj_par_nom=nm();
  if(!ex&&(!p.nom||!p.proprietaire||!p.categorie_site)){bad.push(`ligne ${i+2} : désignation, gestion et catégorie obligatoires pour un nouveau site`);continue}
  const {data,error}=await (ex?sb.from("sites").update(p).eq("id",ex.id).select().single():sb.from("sites").insert(p).select().single());
  if(error)bad.push(`ligne ${i+2} : ${errMsg(error)}`);else{ex?upd++:ins++;if(!ex)sites.push(data)}}
 m.style.color=bad.length?"":"var(--ok)";m.innerHTML=`${ins} site(s) créé(s), ${upd} mis à jour.`+(bad.length?`<br>${bad.length} ligne(s) rejetée(s) : ${bad.slice(0,15).map(esc).join(" · ")}${bad.length>15?" …":""}`:"");await load()};
$("imgeo").onclick=async()=>{const m=$("immsg"),todo=sites.filter(s=>!hasGeo(s)&&(s.adresse||s.commune));let ok=0;m.style.color="";if(!todo.length){m.textContent="Tous les sites ayant une adresse sont déjà localisés.";return}
 for(let i=0;i<todo.length;i++){const s=todo[i];m.textContent=`Géocodage ${i+1}/${todo.length}…`;const r=await geocode([s.numero,s.adresse,s.code_postal,s.commune].filter(Boolean).join(" "));
  if(r){const {error}=await sb.from("sites").update({latitude:r[0],longitude:r[1],gps_precision:null,gps_releve_le:null,gps_source:"adresse",maj_par:me.id,maj_par_nom:nm()}).eq("id",s.id).is("latitude",null);if(!error)ok++}await new Promise(z=>setTimeout(z,120))}
 m.style.color="var(--ok)";m.textContent=`${ok} site(s) localisé(s) sur ${todo.length} à partir de l'adresse. Ces positions sont approximatives : elles seront à confirmer lors des visites sur place.`;await load()};

// ===== POSITIONS PROPOSÉES : OpenStreetMap (Nominatim) d'après le nom, sinon Base Adresse Nationale d'après l'adresse =====
// Règles d'usage de Nominatim : une requête par seconde au plus. Les positions enregistrées gardent le « ? » (gps_source renseigné).
const PPBOX="3.70,43.73,4.06,43.50",PPSTOP=new Set("TERRAIN TERRAINS DE DU DES LA LE LES L D ET A AU AUX N SALLE COUVERT COUVERTE SYNTHETIQUE STABILISE HERBE GAZON BATIMENT PARC SQUARE JARDIN COMPLEXE SPORTIF SPORTIVE SPORTS SPORT ESPACE CLUB HOUSE MONTPELLIER".split(" "));
const ppMots=t=>[...new Set(norm(t).toUpperCase().replace(/\([^)]*\)/g," ").split(/[^A-Z0-9]+/).filter(w=>w.length>2&&!PPSTOP.has(w)&&!/^\d+$/.test(w)&&!/^\d+X\d+$/.test(w)))];
const PPKO=new Set(["highway","place","boundary","landuse","natural","waterway","railway","route"]);
let PP=[],PPRUN=false,PPMAP=null,PPLAY=null;const zz=ms=>new Promise(r=>setTimeout(r,ms));
async function ppOsm(s){const mots=ppMots(s.nom);if(!mots.length)return null;
 const qs=[norm(s.nom).replace(/\([^)]*\)/g," ").replace(/\s+/g," ").trim(),mots.join(" ")].filter((q,i,a)=>a.indexOf(q)===i);
 for(const q of qs){if(!PPRUN)return null;let j=[];try{const r=await fetch(`https://nominatim.openstreetmap.org/search?format=jsonv2&limit=8&countrycodes=fr&accept-language=fr&bounded=1&viewbox=${PPBOX}&q=${encodeURIComponent(q+" "+(s.commune||"Montpellier"))}`);j=r.ok?await r.json():[]}catch(_){}await zz(1100);
  // on retient le premier résultat qui n'est pas une rue ou un quartier et dont le nom partage un mot significatif avec la désignation
  const f=j.find(x=>!PPKO.has(x.category)&&ppMots(x.name||x.display_name).some(w=>mots.includes(w)));if(f)return{lat:+f.lat,lon:+f.lon,src:"osm",lib:f.display_name}}return null}
async function ppAdr(s){const q=[s.numero,s.adresse,s.code_postal,s.commune].filter(Boolean).join(" ");if(!s.adresse||q.length<4)return null;
 try{const r=await fetch("https://api-adresse.data.gouv.fr/search/?limit=1&q="+encodeURIComponent(q));const j=await r.json(),f=j.features&&j.features[0];await zz(150);
  return f&&f.properties.score>.5?{lat:f.geometry.coordinates[1],lon:f.geometry.coordinates[0],src:"adresse",lib:f.properties.label}:null}catch(_){return null}}
function ppDraw(){$("pp_rows").innerHTML=PP.map((p,i)=>`<tr data-pp="${i}" style="cursor:pointer"><td><input type="checkbox" data-ppc="${i}"${p.ok?" checked":""}${p.r?"":" disabled"} aria-label="Retenir la proposition"></td><td>${esc(p.s.code||"")}</td><td>${esc(p.s.nom)}</td><td>${p.r?esc(p.r.lib):'<span class="off">Aucune proposition</span>'}</td><td class="nw">${p.r?(p.r.src==="osm"?"OpenStreetMap":"Adresse"):""}</td></tr>`).join("");
 const n=PP.filter(p=>p.r).length;$("pp_save").classList.toggle("hide",PPRUN||!n);
 if(!LOK())return;$("pp_map").classList.toggle("hide",!n);if(!n)return;
 if(!PPMAP){PPMAP=L.map("pp_map");fonds(PPMAP);PPLAY=L.layerGroup().addTo(PPMAP)}PPLAY.clearLayers();const b=[];
 PP.forEach((p,i)=>{if(!p.r)return;b.push([p.r.lat,p.r.lon]);L.marker([p.r.lat,p.r.lon],{icon:qIcon(p.ok?colOf(p.s):"#9aa0a6",15),title:p.s.nom}).bindTooltip(`${esc(p.s.nom)}<br><small>${p.r.src==="osm"?"OpenStreetMap":"Adresse"}</small>`).on("click",()=>{const r=$("pp_rows").querySelector(`[data-pp="${i}"]`);if(r)r.scrollIntoView({block:"nearest"})}).addTo(PPLAY)});
 setTimeout(()=>{PPMAP.invalidateSize();if(!PPMAP._fit&&b.length){PPMAP.fitBounds(b,{paddingTopLeft:[30,60],paddingBottomRight:[30,20],maxZoom:16});PPMAP._fit=1}},50)}
$("pp_go").onclick=async()=>{const todo=sites.filter(s=>s.actif!==false&&!hasGeo(s));if(!todo.length){$("pp_m").textContent="Tous les équipements actifs ont déjà des coordonnées.";return}
 PP=todo.map(s=>({s,r:null,ok:false}));PPRUN=true;if(PPMAP)PPMAP._fit=0;$("pp_go").disabled=true;$("pp_stop").classList.remove("hide");$("pp_save").classList.add("hide");$("pp_m").style.color="";
 for(let i=0;i<PP.length&&PPRUN;i++){$("pp_m").textContent=`Recherche ${i+1}/${PP.length} : ${PP[i].s.nom}…`;const p=PP[i];p.r=await ppOsm(p.s)||(PPRUN?await ppAdr(p.s):null);p.ok=!!p.r;if(PPMAP)PPMAP._fit=0;if(i%3===2||i===PP.length-1)ppDraw()}
 const stop=!PPRUN;PPRUN=false;$("pp_go").disabled=false;$("pp_stop").classList.add("hide");if(PPMAP)PPMAP._fit=0;ppDraw();
 const no=PP.filter(p=>p.r&&p.r.src==="osm").length,na=PP.filter(p=>p.r&&p.r.src==="adresse").length;
 $("pp_m").textContent=`${stop?"Recherche arrêtée. ":""}${no+na} proposition(s) sur ${PP.length} équipement(s) : ${no} trouvée(s) par le nom dans OpenStreetMap, ${na} d'après l'adresse. Vérifiez-les sur la carte avant d'enregistrer.`};
$("pp_stop").onclick=()=>{PPRUN=false;$("pp_m").textContent="Arrêt en cours…"};
$("pp_rows").onchange=e=>{const c=e.target.closest("[data-ppc]");if(!c)return;PP[+c.dataset.ppc].ok=c.checked;ppDraw()};
$("pp_rows").onclick=e=>{if(e.target.closest("input"))return;const t=e.target.closest("[data-pp]");if(!t||!PPMAP)return;const p=PP[+t.dataset.pp];if(p.r)PPMAP.setView([p.r.lat,p.r.lon],17)};
$("pp_all").onchange=e=>{PP.forEach(p=>{if(p.r)p.ok=e.target.checked});ppDraw()};
$("pp_save").onclick=async()=>{const L2=PP.filter(p=>p.ok&&p.r);if(!L2.length){$("pp_m").textContent="Aucune proposition cochée.";return}if(!confirm(`Enregistrer ${L2.length} position(s) proposée(s) ? Les équipements resteront marqués « ? » jusqu'à leur vérification sur place.`))return;
 // Une proposition ne remplace jamais une position relevée entre-temps (sur un autre appareil) : on relit la base et on n'écrit que si la position est encore vide
 $("pp_save").disabled=true;await load();let ok=0,ko=0,deja=0;for(const p of L2){const cur=sites.find(s=>s.id===p.s.id);if(!cur||hasGeo(cur)){deja++;continue}
  const {data,error}=await sb.from("sites").update({latitude:+p.r.lat.toFixed(7),longitude:+p.r.lon.toFixed(7),gps_precision:null,gps_releve_le:null,gps_source:p.r.src,maj_par:me.id,maj_par_nom:nm()}).eq("id",p.s.id).is("latitude",null).select("id");error?ko++:data&&data.length?ok++:deja++}
 $("pp_save").disabled=false;PP=PP.filter(p=>!(p.ok&&p.r));$("pp_m").style.color=ko?"":"var(--ok)";$("pp_m").textContent=`${ok} position(s) enregistrée(s)${deja?`, ${deja} ignorée(s) car déjà localisée(s) entre-temps (votre position est conservée)`:""}${ko?`, ${ko} refusée(s)`:""}.`;ppDraw();await load()};

// ===== DATA ES (ministère des Sports) – étape 1 : copie locale, périmètre, rapprochements avec les équipements SportMap =====
// Périmètre : équipements de la Ville sur Montpellier, équipements de la Métropole sur ses 31 communes. Données ouvertes (Licence Ouverte 2.0).
const DEAPI="https://equipements.sports.gouv.fr/api/explore/v2.1/catalog/datasets/data-es/exports/json",DEFICHE=c=>`https://equipements.sports.gouv.fr/explore/dataset/data-es/table/?q=${encodeURIComponent(c)}`;
const MMM={"34022":"Baillargues","34027":"Beaulieu","34057":"Castelnau-le-Lez","34058":"Castries","34077":"Clapiers","34087":"Cournonsec","34088":"Cournonterral","34095":"Fabrègues","34116":"Grabels","34120":"Jacou","34123":"Juvignac","34129":"Lattes","34134":"Lavérune","34090":"Le Crès","34163":"Montaud","34169":"Montferrier-sur-Lez","34172":"Montpellier","34179":"Murviel-lès-Montpellier","34198":"Pérols","34202":"Pignan","34217":"Prades-le-Lez","34227":"Restinclières","34244":"Saint-Brès","34249":"Saint-Drézéry","34256":"Saint-Geniès-des-Mourgues","34259":"Saint-Georges-d'Orques","34270":"Saint-Jean-de-Védas","34295":"Saussan","34307":"Sussargues","34327":"Vendargues","34337":"Villeneuve-lès-Maguelone"};
const MMMN=new Set(Object.values(MMM).map(c=>norm(c).replace(/[^a-z]/g,"")));
const DEPER={ville:"Ville de Montpellier",metropole:"Métropole",autre:"Hors périmètre"};
let DE=[],DEL=[],DEI={},DEOK=false;   // DE : copie Data ES (sans le brut) ; DEL : rapprochements ; DEI : index par code
async function deLoad(){const c="equip_numero,inst_numero,equip_nom,inst_nom,type_nom,famille,prop_type,prop_nom,commune,code_insee,code_postal,adresse,latitude,longitude,acces_libre,maj_date,perimetre,present,importe_le";
 let r=[];for(let i=0;;i+=1000){const {data,error}=await sb.from("dataes").select(c).order("equip_numero").range(i,i+999);if(error){DEOK=false;DE=[];DEL=[];DEI={};return}r=r.concat(data);if(data.length<1000)break}
 const l=await sb.from("site_dataes").select("*"),u=await sb.from("dataes_suivi").select("*");DE=r;DEL=l.error?[]:l.data||[];SU=u.error?{}:Object.fromEntries((u.data||[]).map(x=>[x.cle,x]));DEI=Object.fromEntries(DE.map(d=>[d.equip_numero,d]));DEOK=true}
const deDe=id=>DEL.filter(l=>l.site_id===id).map(l=>DEI[l.equip_numero]||{equip_numero:l.equip_numero});
// Lecture d'un enregistrement Data ES quel que soit le format (API JSON, export JSON ou CSV) : on essaie plusieurs noms de champs
const deVal=v=>v==null?"":typeof v==="object"&&!Array.isArray(v)?(v.name||v.label||v.nom||""):Array.isArray(v)?v.join(", "):String(v);
function dePick(o,...k){for(const x of k){if(o[x]!=null&&deVal(o[x]).trim()!=="")return deVal(o[x]).trim()}return ""}
function deCoord(o){let c=o.equip_coordonnees??o.coordonnees??o.geo_point_2d??o.equip_coord;let la=null,lo=null;
 if(typeof c==="string"&&/^\s*[\[{]/.test(c)){try{c=JSON.parse(c)}catch(_){}}   // export CSV : la valeur JSON arrive écrite en texte
 if(c&&typeof c==="object"&&c.type==="Point"&&Array.isArray(c.coordinates))c={lon:c.coordinates[0],lat:c.coordinates[1]};
 if(c&&typeof c==="object"&&!Array.isArray(c)){la=c.lat;lo=c.lon??c.lng}else if(Array.isArray(c)){la=c[0];lo=c[1]}else if(typeof c==="string"&&c.includes(",")){[la,lo]=c.split(",").map(x=>x.trim())}
 if(la==null){la=o.equip_y??o.latitude;lo=o.equip_x??o.longitude}la=parseFloat(String(la??"").replace(",","."));lo=parseFloat(String(lo??"").replace(",","."));
 if(isFinite(la)&&isFinite(lo)&&Math.abs(la)<15&&Math.abs(lo)>40)[la,lo]=[lo,la];   // ordre longitude, latitude
 return isFinite(la)&&isFinite(lo)&&Math.abs(la)<=90&&Math.abs(lo)<=180&&(la||lo)?[la,lo]:[null,null]}
function deNorm(o){const num=dePick(o,"equip_numero","equip_num","numero_equipement");if(!num)return null;
 const insee=dePick(o,"new_code","com_code","inst_com_code","code_insee","insee","equip_com_code"),com=dePick(o,"new_name","com_nom","inst_com_nom","commune","equip_com_nom","inst_commune");
 const epci=norm(dePick(o,"epci_code","epci_siren")+" "+dePick(o,"epci_nom","epci")),dans=epci.includes("243400017")||/montpellier.*metropole/.test(epci)||!!MMM[insee]||MMMN.has(norm(com).replace(/[^a-z]/g,""));
 if(!dans)return null;
 const pt=dePick(o,"equip_prop_type","inst_prop_type","prop_type","proprietaire_type"),pn=dePick(o,"equip_prop_nom","inst_prop_nom","proprietaire_nom","prop_nom"),np=norm(pt+" "+pn);
 const mtp=insee==="34172"||norm(com).replace(/[^a-z]/g,"")==="montpellier";
 const per=/intercommun|epci|groupement|metropole|etablissement public de cooperation/.test(np)?"metropole":(/commun/.test(norm(pt))&&mtp)?"ville":"autre";
 const [la,lo]=deCoord(o);
 return{equip_numero:num,inst_numero:dePick(o,"inst_numero","inst_num")||null,equip_nom:dePick(o,"equip_nom","nom")||null,inst_nom:dePick(o,"inst_nom")||null,type_nom:dePick(o,"equip_type_name","equip_type_nom","equip_type","type_nom")||null,
  famille:dePick(o,"equip_type_famille","equip_famille","famille")||null,prop_type:pt||null,prop_nom:pn||null,commune:com||MMM[insee]||null,code_insee:insee||null,code_postal:dePick(o,"inst_cp","code_postal","cp")||null,
  adresse:dePick(o,"inst_adresse","adresse")||null,latitude:la,longitude:lo,acces_libre:dePick(o,"equip_acc_libre","acces_libre")||null,maj_date:dePick(o,"equip_maj_date","date_maj","maj_date")||null,perimetre:per,present:true,importe_le:new Date().toISOString(),brut:o}}
async function deEnregistrer(recs){const m=$("de_m"),seen=new Map();recs.forEach(o=>{const r=deNorm(o);if(r&&!seen.has(r.equip_numero))seen.set(r.equip_numero,r)});const L2=[...seen.values()];
 if(!L2.length){m.textContent="Aucun équipement de Montpellier Méditerranée Métropole dans ces données. Vérifiez le fichier ou réessayez plus tard.";return false}
 for(let i=0;i<L2.length;i+=400){m.textContent=`Enregistrement ${Math.min(i+400,L2.length)}/${L2.length}…`;const {error}=await sb.from("dataes").upsert(L2.slice(i,i+400),{onConflict:"equip_numero"});if(error){m.textContent="Enregistrement impossible : "+errMsg(error);return false}}
 const abs=DE.filter(d=>d.present!==false&&!seen.has(d.equip_numero)).map(d=>d.equip_numero);   // disparus de Data ES depuis le dernier import
 for(let i=0;i<abs.length;i+=200)await sb.from("dataes").update({present:false}).in("equip_numero",abs.slice(i,i+200));
 await deLoad();const n=k=>L2.filter(r=>r.perimetre===k).length;m.style.color="var(--ok)";
 m.textContent=`${L2.length} équipement(s) Data ES dans la Métropole : ${n("ville")} de la Ville de Montpellier, ${n("metropole")} de la Métropole, ${n("autre")} d'autres propriétaires (hors périmètre).${abs.length?` ${abs.length} équipement(s) n'apparaissent plus dans Data ES.`:""}`;deStats();return true}
$("de_api").onclick=async()=>{const m=$("de_m");m.style.color="";$("de_api").disabled=true;let recs=null;
 for(const w of ['epci_code="243400017"','dep_code="34"']){m.textContent="Téléchargement depuis Data ES…";try{const r=await fetch(DEAPI+"?where="+encodeURIComponent(w));if(r.ok){const j=await r.json();if(Array.isArray(j)&&j.length){recs=j;break}}}catch(_){}}
 if(!recs){m.textContent="Data ES ne répond pas depuis l'appli. Téléchargez l'export (JSON ou CSV) sur equipements.sports.gouv.fr, filtré sur l'Hérault, puis importez le fichier ci-dessous.";$("de_api").disabled=false;return}
 await deEnregistrer(recs);$("de_api").disabled=false};
$("de_fb").onclick=()=>$("de_f").click();
$("de_f").onchange=async e=>{const f=e.target.files[0];if(!f)return;const m=$("de_m");m.style.color="";m.textContent="Lecture du fichier…";const t=await f.text();let recs=[];
 try{if(/^\s*[\[{]/.test(t)){const j=JSON.parse(t);recs=Array.isArray(j)?j:(j.results||j.records||[]).map(x=>x.fields||x)}else recs=parseCSV(t)}catch(_){m.textContent="Fichier illisible : choisissez l'export JSON ou CSV de Data ES.";return}
 await deEnregistrer(recs);e.target.value=""};
// Catégorie SportMap la plus proche d'un type Data ES (sert seulement à classer les propositions)
function deCat(d){const t=norm((d.type_nom||"")+" "+(d.famille||""));return /tennis de table|ping/.test(t)?"tennis_table":/piscine|bassin|natation/.test(t)?"piscine":/boul|petanque/.test(t)?"boulodrome":/tennis|padel/.test(t)?"tennis":/basket/.test(t)?"basket":/gymnase|salle multisport/.test(t)?"gymnase":/dojo|combat|boxe|danse|musculation|cardio|escrime|gymnastique|halterophilie|lutte|cours collectifs|salle/.test(t)?"salle_sports":/multisport|city|plateau/.test(t)?"multisports":/football|rugby|athletisme|grand jeu|terrain/.test(t)?"stade":/fitness|agres|parcours|street|workout/.test(t)?"agres_fitness":"autre"}
const CATPROCHE={gymnase:["salle_sports","peps"],salle_sports:["gymnase","peps"],peps:["gymnase","salle_sports"],stade:["multisports"],multisports:["basket","stade"],basket:["multisports"]};
function deScore(d,s){const dist=L.latLng(d.latitude,d.longitude).distanceTo([+s.latitude,+s.longitude]);if(dist>200)return null;let sc=dist<=30?3:dist<=80?2:1,why=[`${Math.round(dist)} m`];
 const c=deCat(d);if(c===s.categorie_site){sc+=2;why.push("même catégorie")}else{
  // un bien déjà rapproché d'un équipement de sa propre catégorie n'est pas l'équipement voisin d'une autre catégorie (ex. le dojo d'un gymnase)
  if(DEL.some(l=>l.site_id===s.id&&DEI[l.equip_numero]&&deCat(DEI[l.equip_numero])===s.categorie_site))return null;
  if((CATPROCHE[c]||[]).includes(s.categorie_site)){sc+=1;why.push("catégorie proche")}else sc-=1}
 const a=ppMots(d.equip_nom+" "+(d.inst_nom||"")),b=ppMots(s.nom),com=a.filter(w=>b.includes(w));if(com.length){sc+=2;why.push("nom : "+com.slice(0,2).join(", ").toLowerCase())}
 if((d.perimetre==="ville")!==(s.proprietaire==="ville"))sc-=1;return{sc,dist,why:why.join(" · ")}}
let DEP=[],DEMAP=null,DELAY=null;
$("de_prop").onclick=()=>{if(!DEOK||!DE.length){$("de_m").textContent="Importez d'abord Data ES.";return}const lies=new Set(DEL.map(l=>l.equip_numero)),cand=sites.filter(s=>s.actif!==false&&hasGeo(s));
 DEP=DE.filter(d=>d.present!==false&&d.perimetre!=="autre"&&!lies.has(d.equip_numero)&&d.latitude!=null).map(d=>{let best=null;cand.forEach(s=>{const r=deScore(d,s);if(r&&(!best||r.sc>best.sc||(r.sc===best.sc&&r.dist<best.dist)))best={s,...r}});return best&&best.sc>=2?{d,...best,ok:best.sc>=5}:null}).filter(Boolean).sort((a,b)=>b.sc-a.sc);
 // Diagnostic quand rien n'est proposé : on dit pourquoi
 const P=DE.filter(d=>d.present!==false),per=P.filter(d=>d.perimetre!=="autre"),nl=per.filter(d=>!lies.has(d.equip_numero)),sg=nl.filter(d=>d.latitude==null),
  loin=nl.filter(d=>d.latitude!=null&&!cand.some(s=>L.latLng(d.latitude,d.longitude).distanceTo([+s.latitude,+s.longitude])<=200)).length;
 const why=!P.length?"la copie Data ES est vide : relancez l'import.":!per.length?`aucun des ${P.length} équipements importés n'est classé Ville ou Métropole : ouvrez « Types de propriétaire trouvés » et envoyez ce détail à l'équipe qui maintient l'appli.`:!nl.length?"tous les équipements Data ES du périmètre sont déjà rapprochés.":
  `sur ${nl.length} équipement(s) Data ES du périmètre non rapprochés, ${sg.length} n'ont pas de coordonnées${sg.length===nl.length?" (réimportez le fichier : cette version lit mieux les coordonnées)":""}, ${loin} n'ont aucun équipement SportMap à moins de 200 m, ${nl.length-sg.length-loin} ont un équipement proche mais trop peu d'indices communs (à rapprocher depuis la fiche).`;
 $("de_m").style.color="";$("de_m").textContent=DEP.length?`${DEP.length} rapprochement(s) proposé(s). Les plus sûrs sont cochés ; vérifiez les autres avant d'enregistrer.`:"Aucune nouvelle proposition : "+why;deDraw()};
function deDraw(){$("de_rows").innerHTML=DEP.map((p,i)=>`<tr data-dp="${i}" style="cursor:pointer"><td><input type="checkbox" data-dpc="${i}"${p.ok?" checked":""} aria-label="Valider ce rapprochement"></td><td><a href="${DEFICHE(p.d.equip_numero)}" target="_blank" rel="noopener">${esc(p.d.equip_numero)}</a><br><b>${esc(p.d.equip_nom||"")}</b><br><small class="meta">${esc([p.d.type_nom,p.d.inst_nom].filter(Boolean).join(" · "))}</small></td><td>${esc(p.s.code||"")}<br><b>${esc(p.s.nom)}</b><br><small class="meta">${esc(SCAT[p.s.categorie_site]||"")}</small></td><td><small>${esc(p.why)}</small></td></tr>`).join("");
 $("de_save").classList.toggle("hide",!DEP.length);$("de_map").classList.toggle("hide",!DEP.length||!LOK());if(!DEP.length||!LOK())return;
 if(!DEMAP){DEMAP=L.map("de_map");fonds(DEMAP);DELAY=L.layerGroup().addTo(DEMAP)}DELAY.clearLayers();const b=[];
 DEP.forEach((p,i)=>{const a=[p.d.latitude,p.d.longitude],z=[+p.s.latitude,+p.s.longitude];b.push(a,z);L.polyline([a,z],{color:p.ok?"#1a73e8":"#9aa0a6",weight:2,dashArray:p.ok?null:"4 4"}).addTo(DELAY);
  L.circleMarker(a,{radius:6,color:"#fff",weight:2,fillColor:"#e37400",fillOpacity:1}).bindTooltip(`Data ES : ${esc(p.d.equip_nom||p.d.equip_numero)}`).on("click",()=>{const r=$("de_rows").querySelector(`[data-dp="${i}"]`);if(r)r.scrollIntoView({block:"nearest"})}).addTo(DELAY);
  L.circleMarker(z,{radius:7,color:"#fff",weight:2,fillColor:colOf(p.s),fillOpacity:1}).bindTooltip(`SportMap : ${esc(p.s.nom)}<br><small>Touchez pour ouvrir la fiche</small>`).on("click",()=>openFi(p.s.id)).addTo(DELAY)});
 setTimeout(()=>{DEMAP.invalidateSize();if(!DEMAP._fit){DEMAP.fitBounds(b,{padding:[30,30],maxZoom:17});DEMAP._fit=1}},50)}
$("de_rows").onchange=e=>{const c=e.target.closest("[data-dpc]");if(c){DEP[+c.dataset.dpc].ok=c.checked;deDraw()}};
$("de_rows").onclick=e=>{if(e.target.closest("input,a"))return;const t=e.target.closest("[data-dp]");if(!t||!DEMAP)return;const p=DEP[+t.dataset.dp];DEMAP.fitBounds([[p.d.latitude,p.d.longitude],[+p.s.latitude,+p.s.longitude]],{padding:[60,60],maxZoom:18})};
$("de_save").onclick=async()=>{const L2=DEP.filter(p=>p.ok);if(!L2.length){$("de_m").textContent="Aucun rapprochement coché.";return}
 const {error}=await sb.from("site_dataes").upsert(L2.map(p=>({site_id:p.s.id,equip_numero:p.d.equip_numero,valide_par:me.id,valide_par_nom:nm()})),{onConflict:"site_id,equip_numero"});
 if(error){$("de_m").textContent="Enregistrement impossible : "+errMsg(error);return}DEP=DEP.filter(p=>!p.ok);if(DEMAP)DEMAP._fit=0;await deLoad();deDraw();$("de_m").style.color="var(--ok)";$("de_m").textContent=`${L2.length} rapprochement(s) enregistré(s).`;deStats()};
function deStats(){if(!DEOK){$("de_st").innerHTML='<p class="msg">Les tables Data ES n\'existent pas encore : exécutez migration_1_17_0_data_es.sql dans Supabase.</p>';return}
 const P=DE.filter(d=>d.present!==false&&d.perimetre!=="autre"),lies=new Set(DEL.map(l=>l.equip_numero)),sl=new Set(DEL.map(l=>l.site_id)),act=sites.filter(s=>s.actif!==false);
 const last=DE.reduce((a,d)=>d.importe_le>a?d.importe_le:a,""),types={};DE.forEach(d=>{const k=(d.prop_type||"(non renseigné)")+" → "+DEPER[d.perimetre];types[k]=(types[k]||0)+1});
 $("de_st").innerHTML=DE.length?`<p class="meta">Dernier import : <b>${last?dDay(last):"—"}</b>. Dans le périmètre : <b>${P.length}</b> équipement(s) Data ES (${P.filter(d=>d.perimetre==="ville").length} Ville, ${P.filter(d=>d.perimetre==="metropole").length} Métropole), dont <b>${P.filter(d=>lies.has(d.equip_numero)).length}</b> rapproché(s) et <b>${P.filter(d=>!lies.has(d.equip_numero)).length}</b> sans équivalent dans SportMap. Équipements SportMap actifs sans code Data ES : <b>${act.filter(s=>!sl.has(s.id)).length}</b> sur ${act.length}.</p><details><summary class="meta">Types de propriétaire trouvés et périmètre retenu</summary><ul class="meta">${Object.entries(types).sort().map(([k,n])=>`<li>${esc(k)} : ${n}</li>`).join("")}</ul></details>`:'<p class="meta">Data ES n\'a pas encore été importé.</p>'}
// Fiche : codes Data ES rapprochés ; l'admin et le responsable de service ajoutent ou retirent un rapprochement
function deFiche(s){const el=$("fdes");if(!el)return;if(!DEOK){el.innerHTML="";return}const L2=deDe(s.id),st=staff();
 let sug=[];if(st&&hasGeo(s)){const lies=new Set(DEL.map(l=>l.equip_numero));sug=DE.filter(d=>d.present!==false&&!lies.has(d.equip_numero)&&d.latitude!=null).map(d=>({d,r:deScore(d,s)})).filter(x=>x.r).sort((a,b)=>b.r.sc-a.r.sc||a.r.dist-b.r.dist).slice(0,3)}
 el.innerHTML=`<h3 style="margin:14px 0 4px;font-size:15px">Data ES (ministère des Sports)</h3>${L2.length?`<ul class="dels">${L2.map(d=>`<li><a href="${DEFICHE(d.equip_numero)}" target="_blank" rel="noopener">${esc(d.equip_numero)}</a> – ${esc(d.equip_nom||"(absent de la copie Data ES)")}${d.type_nom?` <small class="meta">${esc(d.type_nom)}</small>`:""}${d.present===false?' <span class="tag s-att">n\'apparaît plus dans Data ES</span>':""}${st?` <button type="button" class="sec ic" data-deu="${esc(d.equip_numero)}" title="Retirer ce rapprochement" aria-label="Retirer ce rapprochement">✕</button>`:""}</li>`).join("")}</ul>`:'<p class="meta" style="margin:0">Aucun équipement Data ES rapproché.</p>'}
 ${st?`<div class="row" style="align-items:end;margin-top:6px"><div><label for="de_c">Ajouter un code Data ES</label><input id="de_c" list="de_dl" placeholder="E034I…" autocomplete="off"><datalist id="de_dl">${sug.map(x=>`<option value="${esc(x.d.equip_numero)}">${esc(x.d.equip_nom||"")}</option>`).join("")}</datalist></div><button type="button" class="sec" id="de_add" style="flex:0 0 auto">Rapprocher</button></div>
  ${sug.length?`<p class="meta" style="margin:4px 0 0">À proximité, non rapprochés : ${sug.map(x=>`<button type="button" class="lnk" data-dea="${esc(x.d.equip_numero)}">${esc(x.d.equip_nom||x.d.equip_numero)}</button> <small>(${esc(x.r.why)})</small>`).join(" ; ")}</p>`:""}<p class="msg" id="de_fm"></p>`:""}`;
 if(!st)return;const lier=async c=>{c=(c||"").trim().toUpperCase();const fm=$("de_fm");if(!DEI[c]){fm.textContent="Code inconnu dans la copie Data ES (importez Data ES ou vérifiez le code).";return}
  const {error}=await sb.from("site_dataes").upsert({site_id:s.id,equip_numero:c,valide_par:me.id,valide_par_nom:nm()},{onConflict:"site_id,equip_numero"});if(error){fm.textContent=errMsg(error);return}await deLoad();deFiche(s)};
 $("de_add").onclick=()=>lier($("de_c").value);el.querySelectorAll("[data-dea]").forEach(b=>b.onclick=()=>lier(b.dataset.dea));
 el.querySelectorAll("[data-deu]").forEach(b=>b.onclick=async()=>{if(!confirm("Retirer ce rapprochement avec Data ES ?"))return;const {error}=await sb.from("site_dataes").delete().eq("site_id",s.id).eq("equip_numero",b.dataset.deu);if(error){alert(errMsg(error));return}await deLoad();deFiche(s)})}

// ===== DATA ES – étape 2 : base corrigée (ce que Data ES devrait contenir) et suivi de la saisie manuelle =====
// Actions : modifier (position relevée, propriétaire, commune), supprimer (équipement supprimé dans AS-Tech, ou décision),
// créer (équipement SportMap actif sans équivalent), à examiner (Data ES sans équivalent, sans décision), inchangé.
const DCA={hors:["Hors périmètre","#dadce0"],modifier:["À modifier","#e37400"],supprimer:["À supprimer","#d93025"],creer:["À créer","#188038"],examiner:["À examiner","#80868b"],inchange:["Inchangé","#1a73e8"],ne_pas_creer:["Ne pas déclarer","#bdc1c6"]};
const DCMOT=["N'existe plus","Pas à la Ville ni à la Métropole","Doublon dans Data ES","Équipement non sportif"],DCPROP={ville:"Commune – Ville de Montpellier",metropole:"EPCI – Montpellier Méditerranée Métropole"};
let SU={},DCR=[],DCMAP=null,DCLAY=null;
const fiable=s=>hasGeo(s)&&!s.gps_source&&(s.verifie_le||s.gps_releve_le);
const ll6=(a,b)=>a==null||b==null?"":`${(+a).toFixed(6)}, ${(+b).toFixed(6)}`;
function dcCalc(){const lk={},sl=new Set();DEL.forEach(l=>{(lk[l.equip_numero]=lk[l.equip_numero]||[]).push(l.site_id);sl.add(l.site_id)});const R=[];
 DE.filter(d=>d.present!==false).forEach(d=>{const ss=(lk[d.equip_numero]||[]).map(id=>sites.find(s=>s.id===id)).filter(Boolean),u=SU[d.equip_numero]||{};
  const r={cle:d.equip_numero,d,ss,ch:[],motif:"",rem:"",lat:d.latitude,lon:d.longitude,per:d.perimetre};
  if(ss.length){const act=ss.filter(s=>s.actif!==false);
   if(!act.length){const m=ss.map(s=>s.motif_revocation);
    if(m.includes("supprime")){r.a="supprimer";r.motif="Équipement supprimé (révoqué dans AS-Tech)"}
    else if(m.includes("hors_collectivite")){r.a="modifier";r.ch.push(["Propriétaire",[d.prop_type,d.prop_nom].filter(Boolean).join(" – ")||"(non renseigné)","Ni la Ville ni la Métropole (propriétaire à préciser)",""]);r.rem="Révoqué dans AS-Tech : ni géré ni propriété de la collectivité"}
    else if(m.every(x=>x==="doublon")){r.a="examiner";r.rem=`Révoqué pour doublon dans AS-Tech (${ss.map(motifTxt).join(", ")}) : rapprochez l'équipement conservé`}
    else{r.a="inchange";r.rem="Révoqué dans AS-Tech : "+ss.map(motifTxt).join(", ")}}
   else{const sp=act.find(fiable),s0=act[0];
    if(sp){const dist=d.latitude==null?null:L.latLng(d.latitude,d.longitude).distanceTo([+sp.latitude,+sp.longitude]);
     if(dist==null||dist>25){r.ch.push(["Coordonnées",ll6(d.latitude,d.longitude)||"(aucune)",ll6(sp.latitude,sp.longitude),dist==null?"":`écart ${Math.round(dist)} m`]);r.nlat=+sp.latitude;r.nlon=+sp.longitude}}
    const want=s0.proprietaire==="metropole"?"metropole":"ville";if(d.perimetre!==want)r.ch.push(["Propriétaire",[d.prop_type,d.prop_nom].filter(Boolean).join(" – ")||"(non renseigné)",DCPROP[want],""]);
    if(s0.commune&&d.commune&&norm(s0.commune).replace(/[^a-z]/g,"")!==norm(d.commune).replace(/[^a-z]/g,""))r.ch.push(["Commune",d.commune,s0.commune,""]);
    r.a=r.ch.length?"modifier":"inchange"}}
  else if(u.decision==="supprimer"){r.a="supprimer";r.motif=u.motif||""}
  else if(u.decision==="conserver"){r.a="inchange";r.rem="Conservé sans équivalent SportMap"}
  else r.a=d.perimetre==="autre"?"hors":"examiner";
  if(ss.length&&u.decision==="supprimer"){r.a="supprimer";r.motif=u.motif||"";r.ch=[];r.nlat=null}   // révocation décidée dans la fiche Data ES
  if(u.corrections&&r.a!=="supprimer")Object.entries(u.corrections).forEach(([k,v])=>{if(v==null||String(v).trim()==="")return;const lab=DCCH[k]||k;r.ch=r.ch.filter(c=>c[0]!==lab);
   r.ch.push([lab,deCur(d,k),String(v),"correction manuelle"]);if(k==="coord"){const m=String(v).match(/(-?\d+(?:[.,]\d+)?)\s*[,;\s]\s*(-?\d+(?:[.,]\d+)?)/);if(m){r.nlat=+m[1].replace(",",".");r.nlon=+m[2].replace(",",".")}}});
  if(r.ch.length&&["inchange","examiner","hors"].includes(r.a))r.a="modifier";
  if(!ss.length&&d.inst_numero){const fr=DE.filter(x=>x.inst_numero===d.inst_numero&&x.equip_numero!==d.equip_numero).flatMap(x=>(lk[x.equip_numero]||[]).map(id=>sites.find(s=>s.id===id))).filter(s=>s&&s.actif!==false);
   if(fr.length){r.par=fr.find(s=>!isProv(s.code))||fr[0];r.rem=[r.rem,`Même installation que ${r.par.code||""} ${r.par.nom}`].filter(Boolean).join(" ; ")}}
  R.push(r)});
 sites.filter(s=>s.actif!==false&&!sl.has(s.id)).forEach(s=>{const u=SU["S"+s.id]||{};
  R.push({cle:"S"+s.id,d:null,ss:[s],per:s.proprietaire==="metropole"?"metropole":"ville",a:u.decision==="ne_pas_creer"?"ne_pas_creer":"creer",motif:"",rem:hasGeo(s)&&!fiable(s)?"Position à confirmer sur place":"",lat:hasGeo(s)?+s.latitude:null,lon:hasGeo(s)?+s.longitude:null,
   ch:[["Nom",""],["Type",SCAT[s.categorie_site]||""],["Adresse",[s.numero,s.adresse].filter(Boolean).join(" ")],["Commune",s.commune||""],["Coordonnées",hasGeo(s)?ll6(s.latitude,s.longitude):""],["Propriétaire",DCPROP[s.proprietaire==="metropole"?"metropole":"ville"]]].map(([c,v])=>[c,"",c==="Nom"?s.nom:v,""]).filter(x=>x[2])})});
 R.forEach(r=>{r.sig=JSON.stringify([r.a,r.ch.map(c=>[c[0],c[2]]),r.motif]);const u=SU[r.cle];r.saisi=u&&u.saisie_sig===r.sig?u.saisie_le:null});
 DCR=R;return R}
const dcAfaire=r=>["modifier","supprimer","creer"].includes(r.a)&&!r.saisi;
const dcPer=r=>{const p=$("dc_p").value;return p==="tous"||(p==="vm"?r.per!=="autre":r.per===p)};
function dcVue(){const f=$("dc_f").value,q=norm($("dc_q").value||"");return DCR.filter(r=>dcPer(r)&&(f==="afaire"?dcAfaire(r):f==="tous"?true:r.a===f)&&(!q||norm([r.cle,r.d&&r.d.equip_nom,r.d&&r.d.inst_nom,r.d&&r.d.commune,r.d&&r.d.type_nom,r.d&&r.d.famille,...r.ss.map(s=>s.nom+" "+(s.code||""))].join(" ")).includes(q)))}
function dcDraw(){if(!DEOK){$("dc_n").textContent="";return}dcCalc();const V=dcVue(),P=DCR.filter(dcPer),n=k=>P.filter(r=>r.a===k).length,a=P.filter(dcAfaire).length;
 $("dc_n").innerHTML=`<b>${a}</b> correction(s) à saisir dans Data ES · ${n("modifier")} à modifier · ${n("supprimer")} à supprimer · ${n("creer")} à créer · ${n("examiner")} à examiner · ${n("inchange")} inchangé(s)${n("ne_pas_creer")?` · ${n("ne_pas_creer")} à ne pas déclarer`:""}${n("hors")?` · ${n("hors")} hors périmètre`:""} — ${V.length} ligne(s) affichée(s)`;
 const dec=r=>{if(r.d&&!r.ss.length){const u=SU[r.cle]||{},v=u.decision==="supprimer"?"sup:"+(u.motif||""):u.decision||"";return `<select data-dcd="${esc(r.cle)}" aria-label="Décision"><option value="">— À examiner —</option>${DCMOT.map(m=>`<option value="sup:${esc(m)}"${v==="sup:"+m?" selected":""}>Supprimer : ${esc(m)}</option>`).join("")}${u.decision==="supprimer"&&!DCMOT.includes(u.motif)?`<option value="sup:${esc(u.motif||"")}" selected>Supprimer : ${esc(u.motif||"")}</option>`:""}<option value="conserver"${v==="conserver"?" selected":""}>Conserver tel quel</option></select><br><button type="button" class="lnk" data-dcc="${esc(r.cle)}">Créer dans SportMap</button>`}
  if(!r.d)return `<select data-dcd="${esc(r.cle)}" aria-label="Décision"><option value="">Créer dans Data ES</option><option value="ne_pas_creer"${r.a==="ne_pas_creer"?" selected":""}>Ne pas déclarer</option></select>`;return ""};
 $("dc_rows").innerHTML=V.slice(0,500).map((r,i)=>`<tr data-dci="${esc(r.cle)}"><td class="nw"><span class="tag" style="background:${DCA[r.a][1]};color:#fff">${DCA[r.a][0]}</span></td>
  <td>${r.d?`<a href="${DEFICHE(r.d.equip_numero)}" target="_blank" rel="noopener">${esc(r.d.equip_numero)}</a><br><b>${esc(r.d.equip_nom||"")}</b><br><small class="meta">${esc([r.d.type_nom,r.d.inst_nom,r.d.commune].filter(Boolean).join(" · "))}</small>`:'<span class="meta">—</span>'}</td>
  <td>${r.ss.map(s=>`<button type="button" class="lnk" data-dco="${s.id}">${esc(s.code||"")} ${esc(s.nom)}</button>`).join("<br>")||'<span class="meta">—</span>'}</td>
  <td>${r.ch.map(c=>`<div><b>${esc(c[0])}</b> : ${c[1]?`<s>${esc(c[1])}</s> → `:""}${esc(c[2])}${c[3]?` <small class="meta">(${esc(c[3])})</small>`:""}</div>`).join("")}${r.motif?`<div><b>Motif</b> : ${esc(r.motif)}</div>`:""}${r.rem?`<div class="meta">${esc(r.rem)}</div>`:""}</td>
  <td>${dec(r)}</td><td class="nw">${r.saisi?dDay(r.saisi):""}</td></tr>`).join("")+(V.length>500?`<tr><td colspan="6" class="meta">… ${V.length-500} ligne(s) de plus : affinez le filtre ou exportez.</td></tr>`:"");
 if(!LOK())return;$("dc_map").classList.toggle("hide",!V.length);if(!V.length)return;if(!DCMAP){DCMAP=L.map("dc_map");fonds(DCMAP);DCLAY=L.layerGroup().addTo(DCMAP)}DCLAY.clearLayers();const b=[];
 V.forEach(r=>{if(r.lat==null&&r.nlat==null)return;const p=r.nlat!=null?[r.nlat,r.nlon]:[r.lat,r.lon];b.push(p);if(r.nlat!=null&&r.lat!=null)L.polyline([[r.lat,r.lon],p],{color:DCA.modifier[1],weight:2,dashArray:"4 4"}).addTo(DCLAY);
  L.circleMarker(p,{radius:r.a==="inchange"?4:7,color:"#fff",weight:2,fillColor:DCA[r.a][1],fillOpacity:1}).bindTooltip(`<b>${DCA[r.a][0]}</b><br>${esc(r.d?r.d.equip_nom||r.d.equip_numero:r.ss[0].nom)}${r.ss.length?"<br><small>Touchez pour ouvrir la fiche SportMap</small>":""}`).on("click",()=>{if(r.ss.length)openFi(r.ss[0].id);else{const t=$("dc_rows").querySelector(`[data-dci="${CSS.escape(r.cle)}"]`);if(t)t.scrollIntoView({block:"nearest"})}}).addTo(DCLAY)});
 setTimeout(()=>{DCMAP.invalidateSize();if(b.length&&!DCMAP._fit){DCMAP.fitBounds(b,{padding:[30,30],maxZoom:16});DCMAP._fit=1}},50)}
["dc_f","dc_q","dc_p"].forEach(i=>$(i).addEventListener("input",()=>{if(DCMAP)DCMAP._fit=0;dcDraw()}));
$("dc_rows").onclick=e=>{const c=e.target.closest("[data-dcc]");if(c){const r=DCR.find(x=>x.cle===c.dataset.dcc);if(r)dcCreer([r]);return}const b=e.target.closest("[data-dco]");if(b){openFi(+b.dataset.dco);return}
 if(e.target.closest("select,a,button,input"))return;const t=e.target.closest("[data-dci]");if(!t)return;const r=DCR.find(x=>x.cle===t.dataset.dci);if(!r)return;if(r.d)openDE(r.d.equip_numero);else openFi(r.ss[0].id)};
// Créer dans SportMap des équipements Data ES sans équivalent : déjà rapprochés, parent = bien de la même installation s'il existe
function dcNom(d){const e=(d.equip_nom||"").trim(),i=(d.inst_nom||"").trim();return(e&&i&&!norm(e).includes(norm(i))?`${e} – ${i}`:e||i||d.equip_numero).toUpperCase().slice(0,200)}
async function dcCreer(L2){L2=L2.filter(r=>r.d&&!r.ss.length);if(!L2.length){$("dc_m").textContent="Aucun équipement Data ES sans équivalent parmi les lignes affichées.";return}
 if(!confirm(`Créer ${L2.length} équipement(s) dans SportMap à partir de Data ES ?\n\n${L2.slice(0,8).map(r=>"• "+dcNom(r.d)+" ("+SCAT[deCat(r.d)]+")").join("\n")}${L2.length>8?"\n…":""}\n\nIls recevront un code provisoire (P…), seront rapprochés de Data ES et marqués « ! » jusqu'à leur vérification sur place.`))return;
 const rows=L2.map(r=>{const d=r.d;return{nom:dcNom(d),proprietaire:d.perimetre==="metropole"?"metropole":"ville",categorie_site:deCat(d),adresse:d.adresse||null,code_postal:d.code_postal||null,commune:(d.commune||"").toUpperCase()||null,
  latitude:d.latitude,longitude:d.longitude,parent:r.par&&!isProv(r.par.code)?r.par.code:null,notes:`Créé depuis Data ES ${d.equip_numero}${d.type_nom?" ("+d.type_nom+")":""}${r.par?" – même installation que "+(r.par.code||"")+" "+r.par.nom:""}`,maj_par:me.id,maj_par_nom:nm()}});
 $("dc_m").style.color="";$("dc_m").textContent="Création en cours…";const {data,error}=await sb.from("sites").insert(rows).select("id,code,nom");if(error){$("dc_m").textContent="Création impossible : "+errMsg(error);return}
 const lk=data.map((s,i)=>({site_id:s.id,equip_numero:L2[i].d.equip_numero,valide_par:me.id,valide_par_nom:nm()}));const e2=await sb.from("site_dataes").insert(lk);
 await load();if(DCMAP)DCMAP._fit=0;dcDraw();$("dc_m").style.color=e2.error?"":"var(--ok)";$("dc_m").textContent=`${data.length} équipement(s) créé(s) dans SportMap (${data.map(s=>s.code).join(", ")})${e2.error?" ; rapprochement impossible : "+errMsg(e2.error):", rapprochés de Data ES"}.`}
$("dc_cr").onclick=()=>dcCreer(dcVue().filter(r=>r.a==="examiner"));
$("dc_rows").onchange=async e=>{const c=e.target.closest("[data-dcd]");if(!c)return;const v=c.value,k=c.dataset.dcd;
 let row={cle:k,decision:null,motif:null,maj_par:me.id,maj_par_nom:nm(),maj_le:new Date().toISOString()};if(v.startsWith("sup:")){row.decision="supprimer";row.motif=v.slice(4)}else if(v)row.decision=v;
 const {error}=await sb.from("dataes_suivi").upsert(row,{onConflict:"cle"});if(error){alert(errMsg(error));return}SU[k]={...(SU[k]||{}),...row};dcDraw()};
$("dc_x").onclick=()=>{const V=dcVue();if(!V.length){$("dc_m").textContent="Aucune ligne à exporter.";return}const lines=[];
 V.forEach(r=>{const base=[DCA[r.a][0],r.d?r.d.equip_numero:"",r.d?r.d.inst_numero||"":"",r.d?r.d.inst_nom||"":"",r.d?r.d.equip_nom||"":"",r.d?r.d.type_nom||"":"",r.d?r.d.commune||"":(r.ss[0].commune||"")],as=r.ss.map(s=>s.code||"").join(", "),nm2=r.ss.map(s=>s.nom).join(" / "),mr=[r.motif,r.rem].filter(Boolean).join(" ; ");
  if(r.ch.length)r.ch.forEach(c=>lines.push([...base,c[0],c[1],c[2],as,nm2,[c[3],mr].filter(Boolean).join(" ; "),r.saisi?dDay(r.saisi):""]));else lines.push([...base,"","","",as,nm2,mr,r.saisi?dDay(r.saisi):""])});
 csvDl(`Data_ES_corrections_${today()}.csv`,["Action","Code équipement Data ES","Code installation","Installation","Équipement","Type","Commune","Champ","Valeur actuelle dans Data ES","Valeur corrigée","Code(s) AS-Tech","Désignation SportMap","Motif / remarque","Saisi dans Data ES le"],lines);$("dc_m").style.color="";$("dc_m").textContent=`${V.length} équipement(s) exporté(s) (${lines.length} ligne(s)).`};
$("dc_mk").onclick=async()=>{const V=dcVue().filter(dcAfaire);if(!V.length){$("dc_m").textContent="Aucune correction à saisir parmi les lignes affichées.";return}
 if(!confirm(`Marquer ${V.length} correction(s) comme saisie(s) dans Data ES ? Elles ne seront plus proposées tant qu'elles ne changent pas.`))return;const now=new Date().toISOString();
 const rows=V.map(r=>({cle:r.cle,saisie_le:now,saisie_sig:r.sig,maj_par:me.id,maj_par_nom:nm(),maj_le:now}));
 for(let i=0;i<rows.length;i+=300){const {error}=await sb.from("dataes_suivi").upsert(rows.slice(i,i+300),{onConflict:"cle"});if(error){$("dc_m").textContent=errMsg(error);return}}
 rows.forEach(r=>{SU[r.cle]={...(SU[r.cle]||{}),...r}});$("dc_m").style.color="var(--ok)";$("dc_m").textContent=`${rows.length} correction(s) marquée(s) comme saisie(s).`;dcDraw()};

const DETYPES=["1501 – Aire de sports de glace sportive", "1503 – Aire de sports de glace ludique", "1504 – Anneau de vitesse", "1505 – Piste de bobsleigh", "1506 – Salle de curling", "101 – Bassin mixte de natation", "102 – Bassin sportif de natation", "103 – Bassin ludique de natation", "104 – Fosse à plongeon", "105 – Fosse à plongée", "106 – Bassin de réception de toboggan", "201 – Terrain de boules", "202 – Terrain de pétanque", "203 – Terrain de boules traditionnelles", "301 – Bowling", "401 – Circuit de vitesse", "404 – Circuit de motocross", "405 – Courses sur piste", "407 – Terrain de trial", "409 – Piste de kart", "410 – Terrain de moto-ball", "501 – Court de tennis", "502 – Autres terrains de pratique de tennis", "3101 – Arènes", "3106 – Salle de spectacle / Zenith", "3108 – Simulateur de chute libre", "3109 – Autres équipements divers", "3001 – Canyon", "3002 – Equipement pour saut à l’élastique", "3003 – Parcours Acrobatique en Hauteur/Site d'accrobranche", "3004 – Parcours de chasse / en campagne", "3005 – Parcours fixe de course d’orientation", "3006 – Piste de pulka / traineau à chiens", "3007 – Site d'escalade en falaise", "3008 – Site de spéléologie sportive et/ou éducative", "3009 – Site de char à voile", "3010 – Via ferrata / Via corda", "3011 – Refuge de montagne", "3012 – Boucle de randonnée", "3013 – Cascade de glace", "3014 – Site de blocs d'escalade", "3015 – Espace de pratique spéléologique", "701 – Domaine de ski alpin", "703 – Tremplin à ski", "704 – Piste de ski indoor", "705 – Domaine nordique", "706 – Piste de luge", "801 – Salle de cours collectifs", "802 – Salle de musculation/cardiotraining", "803 – Bassin d'exercices aquatiques", "804 – Aire de fitness/street workout", "1001 – Stade d’athlétisme", "1002 – Aire de lancer", "1003 – Aire de saut", "1004 – Piste d'athlétisme isolée", "1005 – Piste d'athlétisme 2 à 4 couloirs", "601 – Anneau / piste de cyclisme", "603 – Espace trial", "604 – Piste de bicross", "605 – Piste de descente", "606 – Relais rando-vélo", "607 – Vélodrome", "608 – Terrain de cyclocross", "609 – Terrain de polo-vélo", "610 – Pumptrack", "611 – Parc Mobil'Ludique", "612 – Urban Freestyle Park", "613 – Stade VTT de proximité", "901 – Carrière", "902 – Carrière de dressage/rond de longe", "903 – Manège", "904 – Parcours d'obstacles", "905 – Piste de course sur le plat", "907 – Terrain de horse-ball", "908 – Terrain de polo", "909 – Parcours de cross", "910 – Hippodrome", "911 – Structure de tourisme équestre", "1701 – Multisports/City-stades", "1101 – Mur ou fronton mixte", "1102 – Mur à gauche", "1103 – Fronton place libre", "1104 – Trinquet", "1105 – Mur de tennis", "1106 – Jaï-Laï", "1201 – Parcours d'initiation", "1202 – Parcours 18 trous", "1204 – Parcours 9 trous", "1205 – Practice", "1206 – Swingolf", "1301 – Parcours sportif/santé", "1401 – Pas de tir à l'arc", "1402 – Pas de tir à la cible", "1403 – Pas de tir aux plateaux", "1801 – Dojo / Salle d'arts martiaux", "1802 – Salle de boxe", "1901 – Salle multisports (gymnase)", "2201 – Salles polyvalentes / des fêtes / non spécialisées", "2101 – Salle de basket", "2102 – Salle de beach-volley", "2103 – Salle de billard", "2104 – Salle de culturisme", "2105 – Salle de danse", "2106 – Salle de gymnastique sportive", "2107 – Salle de handball", "2108 – Salle de lutte", "2109 – Salle de patinage sur roulette", "2110 – Salle de raquetball", "2111 – Salle de tennis de table", "2112 – Salle de trampoline", "2113 – Salle de volley-ball", "2114 – Salle d'échecs", "2115 – Salle d'escrime", "2116 – Salle d'haltérophilie", "2117 – Salle ou terrain de squash", "2118 – Piste de padel", "2119 – Salle ou terrain de badminton", "2120 – Terrain de AirBadminton", "2123 – Terrain de quilles", "2124 – Terrain de balle au tambourin", "2125 – Salle ou terrain de paintball", "2126 – Salle ou terrain de jorkyball", "2127 – Terrain de ballon au poing/long paume", "2128 – Terrain de soccer", "2129 – Salle autonome connectée", "2130 – Triathlon Immersive Rooms", "2131 – Parkour/blocpark", "2401 – Site d'activités aquatiques et nautiques", "2402 – Baignade aménagée", "2403 – Circuit de motonautisme", "2404 – Stade de ski nautique", "2405 – Stade d’eau vive", "2406 – Stade d’aviron", "2407 – Stade de canoë-kayak de vitesse", "2408 – Stade mixte", "2409 – Terrain de kayak polo", "2410 – Point d'embarquement et de débarquement isolé", "2411 – Bâtiment Nautique", "2412 – Stockage Nautique", "2414 – Site de plongée", "2415 – Tank à ramer", "2416 – Téléski nautique", "2417 – Port de plaisance", "2418 – Zone de mouillage", "2419 – Dispositif de franchissement", "2420 – Site de pêche", "2301 – Aire mixte (décollage et atterissage)", "2302 – Aire de décollage", "2303 – Aire d'atterrissage", "2304 – Piste d’aérodrome / d'aéroport", "2305 – Site d'aérostation", "2306 – Piste ULM", "2307 – Site de glisse aérotractée", "2501 – Site de modélisme automobile", "2502 – Site de voile radio commandée", "2503 – Site d'aéromodélisme", "2504 – Site de modèle réduit (motonautisme)", "2601 – Anneau de Roller", "2602 – Espace de vélo-freestyle", "2603 – Skatepark", "2701 – Structure Artificielle d'Escalade", "2702 – Salle de blocs artificiels d'escalade", "2703 – Blocs artificiels d'escalade", "2801 – Terrain mixte", "2802 – Terrain de football", "2803 – Terrain de rugby", "2804 – Terrain de football américain", "2805 – Terrain de rugby à XIII", "2806 – Terrain de baseball /softball", "2808 – Terrain de cricket", "2809 – Terrain de hockey sur gazon", "2901 – Terrain de basket-ball", "2902 – Terrain de beach-volley", "2903 – Terrain de handball", "2904 – Terrain de volley-ball", "2905 – Terrain de basket-ball 3x3", "2906 – Terrain de handball 4x4", "2907 – Terrain de beach-hand", "2908 – Terrain de futsal extérieur", "2909 – Terrain de foot 5x5", "2910 – Terrain de baseball 5", "2911 – Terrain de street hockey", "2913 – Mini terrain de rugby à 5", "2914 – Terrain de beach soccer", "2915 – But/Panier isolé de sport collectif"];
// Champs de Data ES corrigeables à la main dans la fiche Data ES (libellés repris dans l'export)
const DCCH={equip_nom:"Nom de l'équipement",inst_nom:"Nom de l'installation",type_nom:"Type d'équipement",adresse:"Adresse",code_postal:"Code postal",commune:"Commune",proprietaire:"Propriétaire",acces_libre:"Accès libre",coord:"Coordonnées",autre:"Autre correction"};
const deCur=(d,k)=>!d?"":k==="coord"?ll6(d.latitude,d.longitude):k==="proprietaire"?[d.prop_type,d.prop_nom].filter(Boolean).join(" – "):k==="autre"?"":(d[k]||"");
let DEC=null,DEMM=null;
function openDE(code){const d=DEI[code];if(!d)return;const row=(k,v)=>v?`<dt>${k}</dt><dd>${esc(v)}</dd>`:"";DEC=code;dcCalc();const r=DCR.find(x=>x.cle===code)||{a:"inchange",ss:[],ch:[]},u=SU[code]||{},cr=u.corrections||{};
 const auto=r.ch.filter(c=>c[3]!=="correction manuelle"),lies=DEL.filter(l=>l.equip_numero===code).map(l=>sites.find(s=>s.id===l.site_id)).filter(Boolean);
 const pres=hasGeo({latitude:d.latitude,longitude:d.longitude})?sites.filter(s=>s.actif!==false&&hasGeo(s)&&!lies.includes(s)).map(s=>({s,dist:L.latLng(d.latitude,d.longitude).distanceTo([+s.latitude,+s.longitude])})).filter(x=>x.dist<=300).sort((a,b)=>a.dist-b.dist).slice(0,4):[];
 const sp=lies.find(fiable),dv=u.decision==="supprimer"?(DCMOT.includes(u.motif)?"sup:"+u.motif:"sup:autre"):u.decision==="conserver"?"conserver":"";
 const inp=(k,extra="")=>`<div><label for="dd_${k}">${DCCH[k]}</label><input id="dd_${k}" value="${esc(cr[k]||"")}" placeholder="${esc(deCur(d,k)||"(vide)")}" ${extra}></div>`;
 $("deT").innerHTML=`${esc(d.equip_nom||d.equip_numero)} <span class="tag" style="background:${DCA[r.a][1]};color:${r.a==="hors"?"#3c4043":"#fff"};vertical-align:middle">${DCA[r.a][0]}</span>`;
 $("deB").innerHTML=`<p class="meta" style="margin:0 0 8px"><a href="${DEFICHE(code)}" target="_blank" rel="noopener">${esc(code)} – voir la fiche nationale</a>${d.present===false?' · <span class="s-att">n\'apparaît plus dans Data ES</span>':""}</p>
 <dl class="fi">${row("Installation",[d.inst_nom,d.inst_numero&&"("+d.inst_numero+")"].filter(Boolean).join(" "))}${row("Type",[d.type_nom,d.famille&&d.famille!==d.type_nom?"– "+d.famille:""].filter(Boolean).join(" "))}${row("Propriétaire",deCur(d,"proprietaire"))}${row("Périmètre",DEPER[d.perimetre])}${row("Adresse",[d.adresse,d.code_postal,d.commune].filter(Boolean).join(", "))}${row("Coordonnées",deCur(d,"coord"))}${row("Accès libre",d.acces_libre)}${row("Mise à jour Data ES",d.maj_date)}</dl>
 <div id="de_mm" style="height:220px;border-radius:8px;margin:8px 0"></div>
 <h3 class="deh">Équipements SportMap rapprochés</h3>${lies.length?`<ul class="dels">${lies.map(s=>`<li><button type="button" class="lnk" data-deo="${s.id}">${esc(s.code||"")} ${esc(s.nom)}</button>${s.actif===false?' <span class="tag s-att">révoqué : '+esc(motifTxt(s))+'</span>':""} <button type="button" class="sec ic" data-deu="${s.id}" title="Retirer ce rapprochement" aria-label="Retirer ce rapprochement">✕</button></li>`).join("")}</ul>`:'<p class="meta" style="margin:0">Aucun équipement SportMap rapproché.</p>'}
 <div class="row" style="align-items:end;margin-top:6px"><div><label for="dd_lien">Rapprocher d'un équipement SportMap</label><input id="dd_lien" list="dd_sl" placeholder="Code AS-Tech ou désignation" autocomplete="off"><datalist id="dd_sl">${sites.filter(s=>s.actif!==false&&!lies.includes(s)).map(s=>`<option value="${esc((s.code||"#"+s.id)+" – "+s.nom)}">`).join("")}</datalist></div><button type="button" class="sec" id="dd_lok" style="flex:0 0 auto">Rapprocher</button></div>
 ${pres.length?`<p class="meta" style="margin:4px 0 0">À proximité : ${pres.map(x=>`<button type="button" class="lnk" data-dea="${x.s.id}">${esc(x.s.code||"")} ${esc(x.s.nom)}</button> <small>(${Math.round(x.dist)} m)</small>`).join(" ; ")}</p>`:""}
 ${lies.length?"":'<p style="margin:6px 0 0"><button type="button" class="sec" id="dd_cre">Créer cet équipement dans SportMap</button></p>'}
 <h3 class="deh">Décision</h3><div class="row"><div><label for="dd_dec">Dans Data ES</label><select id="dd_dec"><option value="">Conserver (avec les corrections ci-dessous)</option>${DCMOT.map(m=>`<option value="sup:${esc(m)}"${dv==="sup:"+m?" selected":""}>Révoquer (supprimer de Data ES) : ${esc(m)}</option>`).join("")}<option value="sup:autre"${dv==="sup:autre"?" selected":""}>Révoquer (supprimer de Data ES) : autre motif…</option>${lies.length?"":`<option value="conserver"${dv==="conserver"?" selected":""}>Conserver tel quel, sans équivalent SportMap</option>`}</select></div><div id="dd_mow" class="${dv==="sup:autre"?"":"hide"}"><label for="dd_mo">Motif</label><input id="dd_mo" value="${esc(dv==="sup:autre"?u.motif||"":"")}"></div></div>
 <h3 class="deh">Corrections à saisir dans Data ES</h3>
 ${auto.length?`<div class="meta" style="margin-bottom:6px">Déduites de SportMap : ${auto.map(c=>`<b>${esc(c[0])}</b> → ${esc(c[2])}`).join(" ; ")}</div>`:""}
 <p class="meta" style="margin:0 0 6px">Ne remplissez que ce qui doit changer : la valeur actuelle de Data ES est affichée en grisé. Une correction saisie ici remplace celle déduite de SportMap pour le même champ.</p>
 <div class="row">${inp("equip_nom")}${inp("inst_nom")}</div>
 <div class="row">${inp("type_nom",'list="dd_tl"')}<datalist id="dd_tl">${DETYPES.map(t=>`<option value="${esc(t)}">`).join("")}</datalist>${inp("proprietaire",'list="dd_pl"')}<datalist id="dd_pl"><option value="${esc(DCPROP.ville)}"><option value="${esc(DCPROP.metropole)}"></datalist></div>
 <div class="row">${inp("adresse")}${inp("code_postal",'inputmode="numeric" maxlength="5" style="max-width:110px"')}${inp("commune")}</div>
 <div class="row"><div><label for="dd_coord">${DCCH.coord}</label><input id="dd_coord" value="${esc(cr.coord||"")}" placeholder="${esc(deCur(d,"coord")||"(aucune dans Data ES)")}">${sp?`<button type="button" class="lnk" id="dd_sp" style="margin-top:4px">Reprendre la position vérifiée de ${esc(sp.code||sp.nom)}</button>`:""}</div>
  <div><label for="dd_acces_libre">${DCCH.acces_libre}</label><select id="dd_acces_libre"><option value="">${esc(d.acces_libre?"Inchangé ("+d.acces_libre+")":"Inchangé")}</option><option${cr.acces_libre==="Oui"?" selected":""}>Oui</option><option${cr.acces_libre==="Non"?" selected":""}>Non</option></select></div></div>
 <label for="dd_autre">${DCCH.autre}</label><textarea id="dd_autre" rows="2" placeholder="Toute autre modification à saisir (éclairage, accessibilité, nombre de terrains…)">${esc(cr.autre||"")}</textarea>
 <p class="msg" id="dd_m"></p>`;
 $("dd_dec").onchange=()=>$("dd_mow").classList.toggle("hide",$("dd_dec").value!=="sup:autre");
 if($("dd_sp"))$("dd_sp").onclick=()=>{$("dd_coord").value=ll6(sp.latitude,sp.longitude)};
 const recharger=async()=>{await deLoad();openDE(code);dcDraw()};
 const lier=async id=>{const {error}=await sb.from("site_dataes").upsert({site_id:id,equip_numero:code,valide_par:me.id,valide_par_nom:nm()},{onConflict:"site_id,equip_numero"});if(error){$("dd_m").textContent=errMsg(error);return}recharger()};
 $("dd_lok").onclick=()=>{const v=$("dd_lien").value.trim(),c=v.split(" – ")[0].trim(),s=sites.find(x=>x.actif!==false&&(x.code===c||"#"+x.id===c))||sites.find(x=>x.actif!==false&&norm(x.nom)===norm(v));if(!s){$("dd_m").textContent="Équipement SportMap introuvable : choisissez-le dans la liste proposée.";return}lier(s.id)};
 $("deB").querySelectorAll("[data-dea]").forEach(b=>b.onclick=()=>lier(+b.dataset.dea));
 $("deB").querySelectorAll("[data-deo]").forEach(b=>b.onclick=()=>openFi(+b.dataset.deo));
 $("deB").querySelectorAll("[data-deu]").forEach(b=>b.onclick=async()=>{if(!confirm("Retirer ce rapprochement ?"))return;const {error}=await sb.from("site_dataes").delete().eq("site_id",+b.dataset.deu).eq("equip_numero",code);if(error){$("dd_m").textContent=errMsg(error);return}recharger()});
 if($("dd_cre"))$("dd_cre").onclick=async()=>{const rr=DCR.find(x=>x.cle===code);if(rr){await dcCreer([rr]);recharger()}};
 if(!$("dDE").open)$("dDE").showModal();
 // mini-carte : point Data ES (orange), position corrigée, équipements SportMap rapprochés
 if(DEMM){DEMM.remove();DEMM=null}if(LOK()){DEMM=L.map("de_mm");fonds(DEMM);const b=[];
  if(d.latitude!=null){b.push([d.latitude,d.longitude]);L.circleMarker([d.latitude,d.longitude],{radius:8,color:"#fff",weight:2,fillColor:"#e37400",fillOpacity:1}).bindTooltip("Position dans Data ES").addTo(DEMM)}
  if(r.nlat!=null){b.push([r.nlat,r.nlon]);L.circleMarker([r.nlat,r.nlon],{radius:8,color:"#e37400",weight:3,fillColor:"#fff",fillOpacity:1}).bindTooltip("Position corrigée").addTo(DEMM);if(d.latitude!=null)L.polyline([[d.latitude,d.longitude],[r.nlat,r.nlon]],{color:"#e37400",dashArray:"4 4",weight:2}).addTo(DEMM)}
  lies.filter(hasGeo).forEach(s=>{b.push([+s.latitude,+s.longitude]);L.marker([+s.latitude,+s.longitude],{icon:pinIcon(colOf(s))}).bindTooltip(esc((s.code||"")+" "+s.nom)).on("click",()=>openFi(s.id)).addTo(DEMM)});
  pres.forEach(x=>L.circleMarker([+x.s.latitude,+x.s.longitude],{radius:5,color:"#fff",weight:1,fillColor:colOf(x.s),fillOpacity:.8}).bindTooltip(esc((x.s.code||"")+" "+x.s.nom)+"<br><small>Touchez pour rapprocher</small>").on("click",()=>{if(confirm(`Rapprocher ${x.s.nom} de cet équipement Data ES ?`))lier(x.s.id)}).addTo(DEMM));
  setTimeout(()=>{DEMM.invalidateSize();if(b.length)DEMM.fitBounds(b,{padding:[30,30],maxZoom:18});else DEMM.setView([43.61,3.877],12)},80)}}
$("dd_ok").onclick=async()=>{const code=DEC;if(!code)return;const v=$("dd_dec").value,u=SU[code]||{};let decision=null,motif=null;
 if(v.startsWith("sup:")){decision="supprimer";motif=v==="sup:autre"?$("dd_mo").value.trim():v.slice(4);if(!motif){$("dd_m").textContent="Indiquez le motif de la révocation.";$("dd_mo").focus();return}}else if(v)decision=v;
 const cr={};Object.keys(DCCH).forEach(k=>{const e=$("dd_"+k);const x=e?String(e.value||"").trim():"";if(x)cr[k]=x});
 if(cr.coord&&!/(-?\d+(?:[.,]\d+)?)\s*[,;\s]\s*(-?\d+(?:[.,]\d+)?)/.test(cr.coord)){$("dd_m").textContent="Coordonnées : saisissez « latitude, longitude » (ex. 43.610400, 3.880600).";return}
 const row={cle:code,decision,motif,corrections:Object.keys(cr).length?cr:null,maj_par:me.id,maj_par_nom:nm(),maj_le:new Date().toISOString()};
 const {error}=await sb.from("dataes_suivi").upsert(row,{onConflict:"cle"});if(error){$("dd_m").textContent=errMsg(error);return}
 SU[code]={...u,...row};dcDraw();openDE(code);$("dd_m").style.color="var(--ok)";$("dd_m").textContent="Enregistré.";setTimeout(()=>{if($("dd_m"))$("dd_m").style.color=""},2500)};
$("dDE").addEventListener("close",()=>{if(DEMM){DEMM.remove();DEMM=null}DEC=null});

// ===== PARAMÈTRES (admin et responsable de service) =====
$("adm").onclick=()=>{const op=$("ad").classList.toggle("hide");$("flt").classList.toggle("hide",!op||tab==="d");$("adm").title=op?"Paramètres":"Retour à l'inventaire";render();if(!op){loadAdmin();regRef();regLoad();loadRevoques();deStats();if(tab==="d")dcDraw()}};
async function loadAdmin(){if(me.role!=="admin")return;
 const [dc,pr]=await Promise.all([sb.from("demandes_compte").select("*").order("created_at",{ascending:false}),sb.from("profiles").select("*").order("created_at",{ascending:false})]);
 const pm=Object.fromEntries((pr.data||[]).map(u=>[(u.email||"").toLowerCase(),u]));
 const cpt=d=>{if(d.statut==="refusee")return "—";const u=pm[d.email.toLowerCase()];return !u?`<span class="off">Pas de compte</span>`:u.premiere_connexion_at?`<span class="on">Connecté (${dDay(u.premiere_connexion_at)})</span>`:`<span class="s-att">Compte créé, jamais connecté</span>`};
 $("drows").innerHTML=(dc.data||[]).map(d=>{const a=d.statut==="en_attente";return `<tr><td>${esc(d.prenom)} ${esc(d.nom)}</td><td>${esc(d.societe)} – ${esc(d.fonction)}</td><td>${esc(d.email)}</td><td>${cpt(d)}</td>
  <td>${a?`<select data-d="${d.id}" aria-label="Rôle à attribuer"><option value="">— Choisir un rôle —</option>${opts(ROLES)}</select>`:(d.statut==="approuvee"?"Approuvée : "+esc(ROLES[d.role_prevu]||d.role_prevu):"Refusée")}</td>
  <td>${a?`<button data-d="${d.id}" data-a="approuvee" data-e="${esc(d.email)}">Approuver</button> <button class="sec" data-d="${d.id}" data-a="refusee">Refuser</button>`:""} <button class="sec ic" data-d="${d.id}" data-a="suppr" title="Supprimer cette demande" aria-label="Supprimer cette demande">${TRASH}</button></td></tr>`}).join("")||`<tr><td colspan="6" class="empty">Aucune demande de compte.</td></tr>`;
 $("urows").innerHTML=(pr.data||[]).map(u=>`<tr><td>${esc(u.prenom)} ${esc(u.nom)}</td><td>${esc(u.societe)} – ${esc(u.fonction)}</td><td>${esc(u.email)}</td>
  <td><select data-u="${u.id}" data-f="role" aria-label="Rôle">${opts(ROLES)}</select></td><td>${u.derniere_connexion?tlTime(u.derniere_connexion):"—"}</td>
  <td><button class="${u.actif?"sec":""}" data-u="${u.id}" data-v="${!u.actif}" title="${u.actif?"Cliquer pour désactiver ce compte":"Cliquer pour activer ce compte"}">${u.actif?"Actif":"Inactif"}</button></td></tr>`).join("");
 (pr.data||[]).forEach(u=>{const s=document.querySelector(`select[data-u="${u.id}"]`);if(s)s.value=u.role});loadAudit()}
async function adm(p){const {error}=await p;$("amsg").textContent=error?"Action impossible : "+errMsg(error):"";if(error)alert("Action impossible : "+errMsg(error));loadAdmin()}
$("urows").onchange=e=>{const t=e.target;if(t.dataset.f==="role")adm(sb.from("profiles").update({role:t.value}).eq("id",t.dataset.u))};
$("urows").onclick=e=>{const b=e.target.closest("button");if(b&&b.dataset.u)adm(sb.from("profiles").update({actif:b.dataset.v==="true"}).eq("id",b.dataset.u))};
$("drows").onclick=async e=>{const b=e.target.closest("button");if(!b)return;
 if(b.dataset.a==="suppr"){if(!confirm("Supprimer cette demande ? Le compte éventuellement déjà créé n'est pas touché."))return;
  const {error}=await sb.from("demandes_compte").delete().eq("id",b.dataset.d);$("cmsg").style.color=error?"":"var(--ok)";$("cmsg").textContent=error?"Suppression impossible : "+errMsg(error):"Demande supprimée.";loadAdmin();return}
 const sel=document.querySelector(`select[data-d="${b.dataset.d}"]`);
 if(b.dataset.a==="approuvee"&&!sel.value){$("cmsg").style.color="";$("cmsg").textContent="Attribuez d'abord un rôle à cette personne avant d'approuver sa demande.";sel.focus();return}
 const {error}=await sb.from("demandes_compte").update({statut:b.dataset.a,role_prevu:sel?sel.value||"superviseur":"superviseur"}).eq("id",b.dataset.d);
 $("cmsg").style.color=error?"":"var(--ok)";$("cmsg").textContent=error?"Action impossible : "+errMsg(error):(b.dataset.a==="approuvee"?`Demande approuvée. Invitez maintenant ${b.dataset.e} dans Supabase (Authentication > Users > Invite user) : son compte sera créé avec ce rôle.`:"Demande refusée.");loadAdmin()};
const AACT={INSERT:"Création",UPDATE:"Modification",DELETE:"Suppression"},ATAB={sites:"Site",photos:"Photo",profiles:"Utilisateur"};
async function loadAudit(){let q=sb.from("audit_log").select("*").order("created_at",{ascending:false}).limit(200);if($("afl").value)q=q.eq("table_nom",$("afl").value);const {data,error}=await q;
 $("arows").innerHTML=error?`<tr><td colspan="5" class="msg">${esc(errMsg(error))}</td></tr>`:(data||[]).map(a=>`<tr><td class="nw">${tlTime(a.created_at)}</td><td>${esc(a.auteur||"—")}</td><td>${esc((ATAB[a.table_nom]||a.table_nom)+" "+(a.libelle||a.objet_id||""))}</td><td>${AACT[a.action]||esc(a.action)}</td><td style="font-size:12px">${esc(a.detail?Object.keys(a.detail).join(", "):"")}</td></tr>`).join("")||`<tr><td colspan="5" class="empty">Aucune entrée.</td></tr>`}
$("abtn").onclick=$("afl").onchange=loadAudit;
$("bkp").onclick=async()=>{const m=$("dmsg");m.style.color="";m.textContent="Préparation…";const o={application:"inventaire_sites",version:"1.22.0",environnement:ENV,date:new Date().toISOString()};
 try{for(const t of ["profiles","demandes_compte","sites","typologies","parametres",...(PH()?["photos"]:[]),"audit_log","modifications","sites_reference"]){const r=await allRows(t);if(r.error)throw r.error;o[t]=r.data}
  for(const t of ["suggestions","dataes","site_dataes","dataes_suivi"]){const r=await allRows(t,t==="dataes"?"equip_numero":t==="site_dataes"?"site_id":t==="dataes_suivi"?"cle":"id");if(!r.error)o[t]=r.data}
  const a=document.createElement("a");a.href=URL.createObjectURL(new Blob([JSON.stringify(o)],{type:"application/json"}));a.download=`inventaire_sites_sauvegarde_${today()}.json`;a.click();setTimeout(()=>URL.revokeObjectURL(a.href),4e3);
  m.style.color="var(--ok)";m.textContent="Sauvegarde téléchargée : conservez le fichier en lieu sûr (il contient des données personnelles)."+(PH()?" Les fichiers des photos ne sont pas inclus (seule leur liste l'est).":"")}catch(e){m.textContent=errMsg(e)}};

// ===== REGISTRE DES MODIFICATIONS (à reporter dans AS-Tech) =====
const ASTF=[["proprietaire","Gestion"],["code","Code"],["nom","Désignation"],["nom_court","Nom court"],["numero","Numéro(s)"],["adresse","Adresse"],["commune","Ville"],["ref_cadastrale","Référence cadastrale"],["genre","Genre"],["typologie","Usage / Typologie."],["parent","Parent"],["erp","ERP"],["latitude","Latitude"],["longitude","Longitude"]];
const ASTL=Object.fromEntries(ASTF),SMFL={categorie_site:"Catégorie (SportMap)",secteur:"Secteur (SportMap)",code_postal:"Code postal (SportMap)",usage:"Usage (SportMap)",fonction_comptable:"Fonction comptable (SportMap)",sous_fonction:"Sous-fonction (SportMap)",notes:"Notes (SportMap)",actif:"Révocation",motif_revocation:"Motif de révocation",doublon_de:"Doublon de (code AS-Tech)",verifie_le:"Vérifié sur place le (SportMap)",gps_precision:"Précision GPS en m (SportMap)",gps_source:"Position proposée (SportMap)"};
const RACT={creation:"Création",modification:"Modification",suppression:"Suppression",revocation:"Révocation"};
const champLab=k=>k?ASTL[k]||SMFL[k]||k:"—";
function astVal(k,v){if(v==null||v==="")return "";if(k==="proprietaire")return v==="metropole"?"METROPOLE":"VILLE";if(k==="erp")return v===true||v==="true"?"1":"0";
 if(k==="typologie"){const t=TYPO.find(x=>x.code===v);return t?`${t.code} / ${t.designation}`:String(v)}if(k==="categorie_site")return SCAT[v]||v;if(k==="secteur")return SSEC[v]||v;if(k==="actif")return v===true||v==="true"?"Actif":"Révoqué";if(k==="motif_revocation")return MREV[v]||v;if(k==="verifie_le")return dDay(v);return String(v)}
let REG=[];
async function regRef(){const {data}=await sb.from("sites_reference").select("date_reference").limit(1);$("rref").textContent=data&&data[0]?tlTime(data[0].date_reference):"— (exécuter migration_1_4_0_registre.sql)"}
async function regLoad(){if(!staff())return;const m=$("rmsg");m.style.color="";m.textContent="Chargement…";const du=$("r_du").value,au=$("r_au").value;
 const mk=()=>{let q=sb.from("modifications").select("*").order("id");if(du)q=q.gte("created_at",new Date(du+"T00:00:00").toISOString());if(au){const d=new Date(au+"T00:00:00");d.setDate(d.getDate()+1);q=q.lt("created_at",d.toISOString())}
  if($("r_nr").checked)q=q.is("reporte_le",null);if(!$("r_sql").checked)q=q.eq("source","appli");if($("r_as").checked)q=q.or(`champ.in.(${[...ASTF.map(x=>x[0]),"actif","motif_revocation","doublon_de"].join(",")}),action.eq.suppression`);return q};
 let rows=[];for(let i=0;;i+=1000){const {data,error}=await mk().range(i,i+999);if(error){m.textContent=errMsg(error);REG=[];regRender();return}rows=rows.concat(data);if(data.length<1000)break}
 const q=norm($("r_q").value);REG=q?rows.filter(r=>norm(r.code+" "+r.designation).includes(q)):rows;m.textContent="";regRender()}
function regRender(){const n=new Set(REG.map(r=>r.code)).size;$("r_n").textContent=REG.length?`${REG.length} modification(s) sur ${n} bien(s)${REG.length>1000?" – seules les 1 000 plus récentes sont affichées, les exports contiennent tout":""}.`:"Aucune modification pour ces critères.";
 $("rrows").innerHTML=REG.slice(-1000).reverse().map(r=>`<tr><td class="nw">${tlTime(r.created_at)}</td><td class="nw">${esc(r.code||"")}</td><td>${esc(r.designation||"")}</td><td>${RACT[r.action]||esc(r.action)}</td><td>${esc(champLab(r.champ))}</td><td>${esc(astVal(r.champ,r.ancienne_valeur))}</td><td><b>${esc(astVal(r.champ,r.nouvelle_valeur))}</b></td><td>${esc(r.auteur||"")}${r.source==="sql"?" (SQL)":""}</td><td class="nw">${r.reporte_le?dDay(r.reporte_le):""}</td></tr>`).join("")}
function csvDl(name,head,lines){const q=v=>{v=v==null?"":String(v);return /[;"\n\r]/.test(v)?'"'+v.replace(/"/g,'""')+'"':v};
 const a=document.createElement("a");a.href=URL.createObjectURL(new Blob(["\uFEFF"+[head,...lines].map(l=>l.map(q).join(";")).join("\r\n")],{type:"text/csv;charset=utf-8"}));a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(a.href),4e3)}
$("r_go").onclick=regLoad;["r_nr","r_as","r_sql"].forEach(i=>$(i).onchange=regLoad);
$("r_x1").onclick=()=>{if(!REG.length){$("rmsg").textContent="Rien à exporter : cliquez d'abord sur Afficher.";return}
 csvDl(`modifications_detail_${today()}.csv`,["Date","Code","Désignation","Action","Champ","Ancienne valeur","Nouvelle valeur","Modifié par","Source","Reporté dans AS-Tech le"],
  REG.map(r=>[tlTime(r.created_at),r.code,r.designation,RACT[r.action]||r.action,champLab(r.champ),astVal(r.champ,r.ancienne_valeur),astVal(r.champ,r.nouvelle_valeur),r.auteur,r.source,r.reporte_le?tlTime(r.reporte_le):""]))};
$("r_x2").onclick=()=>{if(!REG.length){$("rmsg").textContent="Rien à exporter : cliquez d'abord sur Afficher.";return}
 const by=new Map();REG.forEach(r=>{const k=r.site_id!=null?"s"+r.site_id:"c"+r.code;if(!by.has(k))by.set(k,[]);by.get(k).push(r)});
 const lines=[...by.entries()].map(([k,l])=>{const last=l[l.length-1],act0=l.some(r=>r.action==="suppression")?"suppression":l.some(r=>r.action==="creation")?"creation":"modification";
  const s=sites.find(x=>x.id===last.site_id),act=act0!=="suppression"&&s&&s.actif===false?"revocation":act0,ch=[...new Set(l.map(r=>champLab(r.champ)).filter(c=>c!=="—"))].join(", ");
  const vals=act==="suppression"||!s?ASTF.map(([f])=>f==="code"?last.code:f==="nom"?last.designation:""):ASTF.map(([f])=>astVal(f,s[f]));
  const prov=[...new Set(l.flatMap(r=>[r.code,r.champ==="code"?r.ancienne_valeur:null,s&&s.code]).filter(isProv))].join(", ");
  return [RACT[act],ch,...vals,s&&s.actif===false?motifTxt(s):"",prov,tlTime(last.created_at),[...new Set(l.map(r=>r.auteur))].join(", ")]}).sort((a,b)=>String(a[3]).localeCompare(String(b[3]),"fr",{numeric:true}));
 csvDl(`modifications_pour_AS-Tech_${today()}.csv`,["Action","Champs modifiés",...ASTF.map(x=>x[1]),"Motif de révocation","Code provisoire","Dernière modification","Modifié par"],lines)};
// Export au format du fichier AS-Tech d'origine : une ligne par bien, le code toujours rempli, les autres cases seulement si elles ont changé
$("r_x3").onclick=()=>{if(!REG.length){$("rmsg").textContent="Rien à exporter : cliquez d'abord sur Afficher.";return}
 const AK=new Set(ASTF.map(x=>x[0])),by=new Map();REG.forEach(r=>{const k=r.site_id!=null?"s"+r.site_id:"c"+r.code;if(!by.has(k))by.set(k,[]);by.get(k).push(r)});
 const lines=[];by.forEach(l=>{const last=l[l.length-1],s=sites.find(x=>x.id===last.site_id),sup=l.some(r=>r.action==="suppression")||!s,cre=!sup&&l.some(r=>r.action==="creation");
  const ch=new Set(l.map(r=>r.champ).filter(c=>AK.has(c)));if(ch.has("latitude")||ch.has("longitude")){ch.add("latitude");ch.add("longitude")}
  const rev=!sup&&s.actif===false&&l.some(r=>r.champ==="actif"||r.champ==="motif_revocation"||r.champ==="doublon_de");
  if(!sup&&!cre&&!rev&&!ch.size)return;   // rien qui concerne AS-Tech
  const act=sup?"suppression":cre?"creation":rev?"revocation":"modification";
  const vals=ASTF.map(([f])=>f==="code"?(s?s.code:last.code)||"":sup?(f==="nom"?last.designation||"":""):(cre||ch.has(f))?astVal(f,s[f]):"");
  lines.push([RACT[act],...vals,rev?motifTxt(s):"",[...ch].map(c=>ASTL[c]).join(", "),tlTime(last.created_at)])});
 lines.sort((a,b)=>String(a[2]).localeCompare(String(b[2]),"fr",{numeric:true}));
 if(!lines.length){$("rmsg").textContent="Aucune modification de champ AS-Tech dans la sélection.";return}
 csvDl(`AS-Tech_champs_modifies_${today()}.csv`,["Action",...ASTF.map(x=>x[1]),"Motif de révocation","Champs modifiés","Dernière modification"],lines);$("rmsg").style.color="";$("rmsg").textContent=`${lines.length} bien(s) exporté(s).`};
$("r_mk").onclick=async()=>{const ids=REG.filter(r=>!r.reporte_le).map(r=>r.id),m=$("rmsg");m.style.color="";if(!ids.length){m.textContent="Aucune modification à marquer : cliquez d'abord sur Afficher.";return}
 if(!confirm(`Marquer ces ${ids.length} modification(s) comme reportées dans AS-Tech ? Elles ne seront plus proposées dans la liste « pas encore reportées ».`))return;let n=0;
 for(let i=0;i<ids.length;i+=500){const {data,error}=await sb.rpc("marquer_reportees",{p_ids:ids.slice(i,i+500)});if(error){m.textContent=errMsg(error);return}n+=data||0}
 await regLoad();m.style.color="var(--ok)";m.textContent=`${n} modification(s) marquée(s) comme reportée(s) dans AS-Tech.`};

// fermeture des fenêtres en cliquant à côté (sauf saisie en cours)
document.querySelectorAll("dialog").forEach(d=>{if(d.id==="dPw"||d.id==="dEd")return;d.addEventListener("click",e=>{if(e.target!==d)return;const r=d.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)d.close()})});
// page de saisie installable sur l'écran d'accueil du téléphone
if("serviceWorker" in navigator)navigator.serviceWorker.register("sw.js").catch(()=>{});
// Bouton « Installer l'application » : visible seulement si l'appli n'est pas déjà installée et que l'appareil le permet
// (Chrome, Edge, Samsung Internet : fenêtre d'installation du navigateur ; iPhone/iPad : marche à suivre)
let DIP=null;const estInstallee=()=>matchMedia("(display-mode: standalone)").matches||navigator.standalone===true,
 estIOS=/iphone|ipad|ipod/i.test(navigator.userAgent)||(navigator.platform==="MacIntel"&&navigator.maxTouchPoints>1);
function instMaj(){$("inst").classList.toggle("hide",estInstallee()||!(DIP||estIOS))}
window.addEventListener("beforeinstallprompt",e=>{e.preventDefault();DIP=e;instMaj()});
window.addEventListener("appinstalled",()=>{DIP=null;instMaj()});
matchMedia("(display-mode: standalone)").addEventListener("change",instMaj);
$("inst").onclick=async()=>{if(DIP){DIP.prompt();try{await DIP.userChoice}catch(_){}DIP=null;instMaj()}else if(estIOS)$("dInst").showModal()};
instMaj();
$("boot").remove();appliquerEnv();start();
