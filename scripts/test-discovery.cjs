// Run with node scripts/test-discovery.cjs. Uses TypeScript shipped with DevEco Studio.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const root = path.resolve(__dirname, '../entry/src/main')
const ts = require(process.env.TYPESCRIPT_PATH || path.join(process.env.DEVECO_HOME || 'C:/Program Files/Huawei/DevEco Studio', 'tools/hvigor/hvigor/node_modules/typescript'))
require.extensions['.ets'] = (mod, file) => {
  const { outputText } = ts.transpileModule(fs.readFileSync(file, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020, esModuleInterop: true }
  })
  mod._compile(outputText,file)
}
const { RecipeRepository } = require('../entry/src/main/ets/model/RecipeRepository.ets')
const { Discovery } = require('../entry/src/main/ets/model/Discovery.ets')
const { RecipeFilter } = require('../entry/src/main/ets/model/RecipeQuery.ets')
const { IngredientMatcher } = require('../entry/src/main/ets/model/IngredientMatcher.ets')
const rows = require('../entry/src/main/ets/data/recipeTags.json')
const repo = RecipeRepository.getInstance()
const all = repo.getAll()
let checks = 0
function test(name,fn) { fn(); console.log('PASS',++checks,name) }
const query = (q='',fields={}) => repo.query(q,Object.assign(new RecipeFilter(),fields))
const ids = recipes => recipes.map(r=>r.id)
test('357 unique IDs',()=>assert.equal(new Set(ids(all)).size,357))
test('metadata keys',()=>assert.deepEqual(ids(rows).sort(),ids(all).sort()))
test('local covers',()=>assert(all.every(r=>fs.existsSync(path.join(root,'resources/rawfile',r.imageUrl)))))
test('six dimensions',()=>assert.deepEqual(Discovery.dimensions.map((_,i)=>Discovery.optionsFor(i).length),[10,16,17,18,29,20]))
test('index integrity',()=>rows.forEach(row=>{
  assert.equal(row.groups.length,5)
  row.groups.forEach((g,i)=>{
    assert.equal(g.length,new Set(g).size)
    g.forEach(t=>{
      assert.equal(Discovery.dimensionOf(t),i+1)
      assert(Discovery.recipes(t).includes(repo.getById(row.id)))
    })
  })
}))
test('all tags agree with filters',()=>Discovery.dimensions.forEach((_,i)=>Discovery.optionsFor(i).forEach(t=>{
  const tags = Array(6).fill('')
  tags[i]=t
  assert.deepEqual(query('',{tags}).map(m=>m.recipe.id),ids(Discovery.recipes(t)))
})))
test('flavour and preparation for every dish',()=>assert(rows.every(r=>r.groups[2].length && r.groups[4].length)))
test('quick meals exclude slow recipes, drinks and condiments',()=>{
  const fast = Discovery.recipes('15分钟快手')
  assert.equal(fast.length,140)
  assert(fast.every(r=>r.cookingTime.startsWith('约') && !['调料','饮品','甜品'].includes(r.category)))
})
test('drink labels',()=>assert(Discovery.recipes('含酒精饮品').every(r=>!Discovery.tags(r.id).includes('下午茶'))))
test('method and time corrections',()=>{
  assert(Discovery.recipes('微波').some(r=>r.name==='太阳蛋'))
  assert(!Discovery.recipes('煎').some(r=>r.name==='太阳蛋'))
  assert(!query('口水鸡',{timeIndex:0}).length)
  assert(!query('排骨山药玉米汤',{timeIndex:1}).length)
})
test('home feed has every recipe once with varied opening categories',()=>{
  const feed=Discovery.browse(all)
  assert.deepEqual(ids(feed).sort(),ids(all).sort())
  assert.equal(new Set(feed.slice(0,6).map(r=>r.category)).size,6)
  assert.deepEqual(Discovery.browse([]),[])
})
test('paired rows: reload, even and odd results',()=>{
  const {RecipeRowSource}=require('../entry/src/main/ets/model/RecipeDataSource.ets')
  const data=new RecipeRowSource([])
  for(const count of [0,1,2,11,12,357,0]){
    data.update(all.slice(0,count))
    assert.equal(data.totalCount(),Math.ceil(count/2))
    for(let i=0;i<data.totalCount();i++){
      assert.equal(data.getData(i),all[2*i])
      if(i*2+1<count) assert.equal(data.rightAt(i),all[i*2+1])
    }
  }
})

test('imported cooking times match reviewed values by ID',()=>{
  for (const [id,time] of Object.entries(require('./cookingTimes.json'))) {
    assert.equal(repo.getById(id).cookingTime,time,id)
  }
})
test('reviewed dish covers are used instead of prep shots',()=>{
  for (const [id,name] of Object.entries(require('./recipeCovers.json'))) {
    assert(repo.getById(id).imageUrl.endsWith('--'+name),id)
  }
})
test('quick',()=>assert.equal(query('',{timeIndex:0}).length,165))
test('inclusive 40 minutes',()=>assert.equal(query('',{timeIndex:1}).length,272))
test('long',()=>assert.equal(query('',{timeIndex:2}).length,85))
test('beginner quick',()=>assert.equal(query('',{timeIndex:0,difficultyIndex:0}).length,93))
test('Sichuan quick',()=>assert.equal(query('',{tags:['','川菜'],timeIndex:0}).length,2))
test('multi-tag',()=>assert(query('豆腐',{tags:['','川菜','','麻辣','豆制品']}).some(m=>m.recipe.name==='麻婆豆腐')))
test('empty intersection',()=>assert.equal(query('',{tags:['甜品','川菜']}).length,0))
test('tomato synonym',()=>assert(query('番茄 鸡蛋').some(m=>m.recipe.name==='西红柿炒鸡蛋')))
test('potato synonym',()=>assert(query('马铃薯').some(m=>m.recipe.name==='酸辣土豆丝')))
test('mixed delimiters',()=>assert.deepEqual(Object.assign(new RecipeFilter(),{ownedText:'番茄 鸡蛋、米饭，葱;姜'}).parseOwned(),['番茄','鸡蛋','米饭','葱','姜']))
test('quantity before ingredient',()=>assert.equal(IngredientMatcher.parseName('20-30g 五花肉'),'五花肉'))
test('tomato sauce',()=>assert(!IngredientMatcher.matchesOne('番茄酱','西红柿')))
test('main ingredients',()=>assert.equal(query('西红柿炒鸡蛋',{ownedText:'番茄 鸡蛋'})[0].coverage,1))
test('missing ingredient',()=>assert(query('西红柿炒鸡蛋',{ownedText:'番茄'})[0].missingMains.includes('鸡蛋')))
test('match order',()=>{const items=query('',{ownedText:'鸡蛋 土豆'});assert(items.every((m,i)=>!i||items[i-1].coverage>=m.coverage))})
test('same name different IDs',()=>assert.equal(query('陈皮排骨汤').length,2))
test('daily menu coverage and rotation',()=>{
 for(let day=1;day<=366;day++) {
   const date=new Date(2026,0,day)
   const fav=ids(Discovery.recipes('川菜'))
   const menu=Discovery.menu(date,0,fav)
   assert.equal(new Set(ids(menu)).size,3)
   assert.equal(menu[0].category,'早餐')
   assert.equal(menu[1].category,'主食')
   assert.deepEqual(ids(menu),ids(Discovery.menu(date,0,fav)))
   assert.notDeepEqual(ids(menu),ids(Discovery.menu(date,1,fav)))
 }
})
test('no remote images or additional permissions',()=>{
 assert(!all.some(r=>/^http/.test(r.imageUrl)))
 assert.match(fs.readFileSync(path.join(root,'module.json5'),'utf8'),/"requestPermissions"\s*:\s*\[\s*\]/)
})
const { RecipeGuide } = require('../entry/src/main/ets/model/RecipeGuide.ets')
test('sorting does not mutate the original category index',()=>{
  for(let i=0;i<Discovery.dimensions.length;i++) {
    for(const tag of Discovery.optionsFor(i)) {
      const original=Discovery.recipes(tag), snapshot=ids(original)
      for(const order of [1,2]) {
        const sorted=RecipeGuide.sorted(original,order)
        const ranks=sorted.map(r=>order===1?RecipeGuide.durationRank(r.cookingTime):r.difficulty)
        assert(ranks.every((v,j)=>!j || ranks[j-1]<=v))
        assert.deepEqual(ids(sorted).sort(),snapshot.slice().sort())
      }
      assert.deepEqual(ids(original),snapshot)
    }
  }
})
test('duration labels order',()=>assert.deepEqual(['约5分钟','约10分钟','约15分钟','40分钟以内','40分钟以上'].map(t=>RecipeGuide.durationRank(t)),[5,10,15,40,41]))
test('prep toggles are reversible, duplicates remain independent',()=>{
  const items=['鸡蛋','牛奶','鸡蛋']
  const flags=[false,false,false]
  const changed=RecipeGuide.toggle(flags,0)
  assert.deepEqual(RecipeGuide.remaining(items,changed),['牛奶','鸡蛋'])
  assert.deepEqual(RecipeGuide.toggle(changed,0),flags)
  assert.deepEqual(RecipeGuide.remaining(items,[true,true,true]),[])
  assert.deepEqual(RecipeGuide.remaining(items,flags),items)
})
test('timer seconds, minutes, hours',()=>assert.deepEqual([0,59,60,3599,3600,3661].map(t=>RecipeGuide.timer(t)),['00:00','00:59','01:00','59:59','1:00:00','1:01:01']))
test('ingredient typography',()=>assert.equal(RecipeGuide.displayLine('鸡蛋 = 1.5 个 * 份数'),'鸡蛋  1.5 个 × 份数'))
// Test the real store with isolated in-memory adapters for HarmonyOS runtime dependencies.
const storeModule={exports:{}}
const code=ts.transpileModule(fs.readFileSync(path.join(root,'ets/model/ShoppingListStore.ets'),'utf8'),{
  compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}
}).outputText
new Function('exports','require','AppStorage',code)(storeModule.exports,()=>({}),{setOrCreate(){}})
const { ShoppingListStore }=storeModule.exports
test('shopping list recognises leading amounts and skips water',()=>{
  const store=new ShoppingListStore()
  assert.equal(store.addIngredients('示例',['1 盒内酯豆腐','20-30g 五花肉','温水 50ml','西红柿 = 1 个']),3)
  assert.deepEqual(store.getItems().map(x=>x.name),['内酯豆腐','五花肉','西红柿'])
  assert.equal(store.getItems()[1].amountText,'20-30g')
})
test('only missing ingredients get merged',()=>{
  const store=new ShoppingListStore()
  const ingredients=['鸡蛋 2 个','生抽 5ml','葱 1 根']
  assert.equal(store.addIngredients('蒸蛋',RecipeGuide.remaining(ingredients,[false,true,true])),1)
  assert.equal(store.addIngredients('煎蛋',['1 个鸡蛋']),1)
  assert.equal(store.getItems().length,1)
  assert.equal(store.getItems()[0].amount,3)
  assert.equal(store.addIngredients('蒸蛋',[]),0)
})
test('Chinese counts and ingredient-first quantities',()=>{
  const store=new ShoppingListStore()
  assert.equal(store.addIngredients('示例',['两瓣大蒜','半个洋葱','八角 3 颗','一个鸡蛋','1 枚咸鸭蛋']),5)
  assert.deepEqual(store.getItems().map(x=>[x.name,x.amount,x.unit]),[
    ['大蒜',2,'瓣'],['洋葱',0.5,'个'],['八角',3,'颗'],['鸡蛋',1,'个'],['咸鸭蛋',1,'枚']
  ])
})
test('mapo tofu list covers all ten ingredient lines',()=>{
  const store=new ShoppingListStore()
  const recipe=all.find(d=>d.name==='麻婆豆腐')
  assert.equal(store.addIngredients(recipe.name,recipe.ingredients),10)
  assert.equal(store.getItems().find(item=>item.name==='大蒜').amount,2)
})
const { Portions }=require('../entry/src/main/ets/model/Portions.ets')
const byName=name=>all.find(r=>r.name===name)
test('pantry normalises aliases, mixed separators and quantity prefixes',()=>{
  assert.deepEqual(IngredientMatcher.parseOwned('番茄，西红柿 2 个鸡蛋+马铃薯 土豆'),['番茄','鸡蛋','马铃薯'])
  assert(IngredientMatcher.matchesOne('剩饭','冷饭'))
  assert(IngredientMatcher.matchesOne('鸡胸肉','鸡肉'))
  for(const pair of [['鸡蛋','咸鸭蛋'],['葱','洋葱'],['玉米','玉米淀粉'],['土豆粉','土豆'],['豆腐','豆腐乳'],['番茄酱','西红柿']]){
    assert(!IngredientMatcher.matchesOne(...pair))
  }
})
test('fully matched and one-missing pantry filters',()=>{
  const complete=query('',{ownedText:'西红柿 鸡蛋',maxMissing:0})
  assert.equal(complete[0].recipe.name,'西红柿炒鸡蛋')
  assert(complete.every(m=>m.coverage===1))
  const partial=query('',{ownedText:'土豆 大蒜',maxMissing:1})
  assert(partial.length && partial.every(m=>m.coverage>0 && m.missingMains.length<=1))
  assert.equal(query('',{ownedText:'不存在的原料'}).length,0)
})
test('multi-line ingredient groups',()=>{
  const names=IngredientMatcher.mainIngredientNames(byName('宫保鸡丁'))
  assert(names.includes('手枪腿') && names.includes('熟花生') && !names.includes('必须配料'))
})
test('round eggs up before computing oil, do not scale times',()=>{
  const r=byName('西红柿炒鸡蛋')
  const dish=Portions.adjust(r,1,3)
  assert.deepEqual(dish.ingredients.slice(0,4),['西红柿 3个','鸡蛋 5个','食用油 20ml','盐 4.5-6g'])
  assert(dish.steps.some(x=>x.includes('加入 3g')))
  assert(dish.steps.some(x=>x.includes('20 秒')))
  assert.deepEqual(dish.ingredients.map(line=>IngredientMatcher.hasLine(['番茄','鸡蛋'],line)),[true,true,false,false,false,false])
  const store=new ShoppingListStore()
  store.addIngredients(r.name,dish.ingredients)
  assert(store.getItems().some(item=>item.name==='鸡蛋' && item.amount===5))
})
test('fixed amounts, fractions and quantities per person',()=>{
  assert(Portions.adjust(byName('凉拌黄瓜'),1,3).ingredients.includes('醋 19.5ml'))
  assert(Portions.adjust(byName('黑椒牛柳'),1,3).ingredients.includes('洋葱 0.25个'))
  assert(Portions.adjust(byName('烤鸡翅'),1,3).ingredients.some(x=>x.includes('9-12个')))
  assert(Portions.adjust(byName('茄子炖土豆'),1,4).ingredients.includes(byName('茄子炖土豆').ingredients[5]))
})
test('manual base, numeric range and original recipe',()=>{
  const r=byName('可乐鸡翅')
  assert.equal(Portions.base(r),0)
  assert.equal(Portions.adjust(r,0,4),r)
  assert.deepEqual(Portions.adjust(r,2,4).ingredients.slice(0,2),['鸡翅 20-24只','可乐 1000ml'])
  assert.equal(Portions.adjust(r,2,4).ingredients[8],r.ingredients[8])
  assert.equal(r.ingredients[1],'可乐 500ml')
})
test('357 recipes preserve identity, original and step count at 1, 3 and 12 people',()=>{
  for(const r of all){
    const snapshot=JSON.stringify(r)
    for(const n of [1,3,12]){
      const result=Portions.adjust(r,Portions.base(r)||2,n)
      assert.equal(result.id,r.id)
      assert.equal(result.ingredients.length,r.ingredients.length)
      assert.equal(result.steps.length,r.steps.length)
      assert(!/NaN|Infinity|undefined/.test(result.ingredients.join(' ')))
    }
    assert.equal(JSON.stringify(r),snapshot)
  }
})
test('explicit meal preference and planned items',()=>{
  const now=new Date(2026,5,23)
  const request=byName('西红柿炒鸡蛋')
  assert.equal(Discovery.menu(now,0,[request.id],'',[request.id])[2].id,request.id)
  for(const key of Discovery.preferences.slice(1)){
    const sample=Discovery.menu(now,0,[],key)
    assert.equal(sample.length,3)
    assert(sample.some(r=>Discovery.tags(r.id).includes(key)))
  }
})
function mockStore(file){
  const module={exports:{}}, saved=new Map(), ui=new Map()
  const prefs={getSync:(k,def)=>saved.get(k)??def,putSync:(k,val)=>saved.set(k,val),flushSync:()=>{}}
  const contents=ts.transpileModule(fs.readFileSync(path.join(root,'ets/model',file+'.ets'),'utf8'),{
    compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}
  }).outputText
  new Function('exports','require','AppStorage',contents)(module.exports,()=>({preferences:{getPreferencesSync:()=>prefs}}),{setOrCreate:(k,v)=>ui.set(k,v)})
  return {models:module.exports,saved,ui}
}
test('planned favorites survive relaunch, batch removal and clearing',()=>{
  const {models,saved,ui}=mockStore('FavoritesStore')
  saved.set('favoriteIds','a,b,c')
  const store=new models.FavoritesStore()
  store.load({})
  store.plan(['a','b','b','x'],true)
  assert.deepEqual(ui.get('plannedIds'),['a','b'])
  store.setPreference('清淡')
  const reloaded=new models.FavoritesStore()
  reloaded.load({})
  assert.equal(ui.get('mealPreference'),'清淡')
  assert.deepEqual(ui.get('plannedIds'),['a','b'])
  reloaded.plan(['a'],false)
  assert.deepEqual(ui.get('plannedIds'),['b'])
  reloaded.removeMany(['c','b'])
  assert.deepEqual(ui.get('favoriteIds'),['a'])
  assert.deepEqual(ui.get('plannedIds'),[])
  reloaded.plan(['a'],true)
  reloaded.clearAll()
  assert.deepEqual(ui.get('plannedIds'),[])
})
test('restore legacy session and serving-aware session',()=>{
  const {models}=mockStore('CookingSessionStore')
  const store=models.CookingSessionStore
  const old=store.parse('abc|1|7|23|1')
  assert(old.paused && old.stepIndex===1 && old.people===0)
  const session=new models.CookingSession('abc',3,9,112,false,2,4)
  assert.deepEqual(store.parse(store.encode(session)),session)
})
test('serving control available only for measurable recipes',()=>{
  const supported=all.filter(Portions.available)
  assert.equal(supported.length,339)
  assert.equal(supported.filter(d=>Portions.base(d)>0).length,51)
  assert(!Portions.available(byName('芝麻烧饼')))
})
test('ingredient annotations preserve ratios and scale absolute weights',()=>{
  const list=Portions.adjust(byName('微波炉蒸蛋'),1,2).ingredients
  assert.equal(list[0],'鸡蛋 4个（约 200g蛋液）')
  assert.equal(list[1],'温水或高汤 200-240ml（蛋液体积的 1.0-1.2 倍）')
  assert(Portions.adjust(byName('麻婆豆腐'),1,2).ingredients.includes('大蒜 4瓣'))
  assert(Portions.adjust(byName('宫保鸡丁'),1,2).ingredients[0].includes('2支'))
})
test('corrected recipes contain no broken markup or empty instructions',()=>{
  const fixes=require('./recipeCorrections.json')
  for(const [id,fix] of Object.entries(fixes)){
    const r=repo.getById(id)
    assert(r,id)
    if(fix.ingredients) assert.deepEqual(r.ingredients,fix.ingredients,id)
    for(const [,after] of fix.replacements??[]) assert([...r.ingredients,...r.steps].some(x=>x.includes(after)),id)
  }
  for(const r of all){
    assert(r.ingredients.length && r.steps.length,r.id)
    for(const line of [...r.ingredients,...r.steps]) assert(line.trim() && !/\\|内脂豆腐|\*\*|!\[/.test(line),r.id)
  }
})
test('fried rice salt range and eggs reflect the source formula',()=>{
  const d=byName('蛋炒饭')
  for(const n of [1,2,3,12]){
    const items=Portions.adjust(d,1,n).ingredients
    assert(items.includes('盐 '+4*n+'-'+6*n+'g'))
    assert(items.includes('鸡蛋 '+Math.floor(n*1.5)+'个'))
  }
})
test('restored ingredient lists carry the actual food',()=>{
  for(const [title,food] of [['虎皮肘子','猪前肘'],['微波葱姜黑鳕鱼','黑鳕鱼'],['螺蛳粉','袋装螺蛳粉'],['半成品意面','半成品意大利面'],['炸薯条','半成品薯条'],['牛油火锅底料','牛油']]){
    const store=new ShoppingListStore()
    store.addFromRecipe(byName(title))
    assert(store.getItems().some(item=>item.name===food),title)
  }
  assert.equal(Portions.base(byName('半成品意面')),2)
  assert(Portions.adjust(byName('速冻水饺'),1,2).ingredients[0].includes('14-20个'))
  assert(!Portions.available(byName('牛油火锅底料')))
})
test('all recipes generate nonempty lists with unique keys, including scaled portions',()=>{
  for(const r of all){
    for(const d of [r,Portions.adjust(r,Portions.base(r)||2,3)]){
      const store=new ShoppingListStore()
      store.addFromRecipe(d)
      const items=store.getItems()
      assert(items.length,r.id)
      assert.equal(new Set(items.map(x=>x.key())).size,items.length,r.id)
      assert(items.every(item=>item.name.trim() && item.amountText && Number.isFinite(item.amount)),r.id)
    }
  }
})
test('tools, dimensions and example batches do not inflate purchases',()=>{
  const store=new ShoppingListStore()
  for(const name of ['戚风蛋糕','香煎五花肉','龟苓膏'])store.addFromRecipe(byName(name))
  assert.equal(store.getItems().find(i=>i.name==='鸡蛋').amount,1)
  assert.equal(store.getItems().find(i=>i.name==='五花肉条').amount,-1)
  assert(!store.getItems().some(i=>['模具或碗','搅拌工具','小锅'].includes(i.name)))
})
test('alias merging preserves weight vs volume and precise decimals',()=>{
  const store=new ShoppingListStore()
  store.addIngredients('示例',['西红柿 0.5kg','番茄 250克','番茄 2个','牛奶 1升','牛奶 250毫升','牛奶 20g','盐 0.1g','盐 0.2克'])
  assert.deepEqual(store.getItems().map(i=>i.amountText),['750g','2个','1250ml','20g','0.3g'])
})
test('ranges add bounds without swallowing exact amounts',()=>{
  const store=new ShoppingListStore()
  store.addIngredients('示例',['20-30g 五花肉','五花肉 25～35克','五花肉 2斤','五花肉 10g'])
  assert.deepEqual(store.getItems().map(i=>i.amountText),['45-65g','2斤','10g'])
})
test('only new quantities are pending after a completed purchase',()=>{
  const store=new ShoppingListStore()
  assert(store.addManual('鸡蛋 5个'))
  store.setChecked(store.getItems()[0].key(),true)
  store.addIngredients('炒蛋',['两个鸡蛋'])
  const item=store.getItems()[0]
  assert.deepEqual([item.checked,item.amount,item.fromRecipe],[false,2,'炒蛋'])
  store.clearChecked()
  assert.equal(store.getItems().length,1)
})
test('manual additions validate input and support Chinese counts',()=>{
  const store=new ShoppingListStore()
  for(const line of ['','   ','水 50ml','123','|', '姜、蒜','鸡蛋\n白菜','西红柿 3-1个','鸡蛋 -1个','鸡蛋 0个'])assert.equal(store.addManual(line),false,line)
  for(const line of ['吐司两片','半个洋葱','２５０ml牛奶'])assert(store.addManual(line),line)
  assert.deepEqual(store.getItems().map(i=>i.amountText),['2片','0.5个','250ml'])
})
test('legacy shopping data survives update, checking and relaunch',()=>{
  const {models,saved}=mockStore('ShoppingListStore')
  saved.set('shoppingItems',JSON.stringify([{name:'番茄',amount:1,unit:'kg',amountText:'1kg',fromRecipe:'原菜谱',checked:false}]))
  const store=new models.ShoppingListStore()
  store.load({})
  store.addManual('西红柿 100g')
  assert.equal(store.getItems()[0].amountText,'1100g')
  store.setChecked(store.getItems()[0].key(),true)
  const next=new models.ShoppingListStore()
  next.load({})
  assert(next.getItems()[0].checked)
  next.clearChecked()
  assert.equal(next.getItems().length,0)
})
test('changing width keeps all recipes in source order, including partial rows',()=>{
  const {RecipeRowSource}=require('../entry/src/main/ets/model/RecipeDataSource.ets')
  const data=new RecipeRowSource(all)
  let reloads=0
  data.registerDataChangeListener({onDataReloaded:()=>reloads++})
  for(const [width,n] of [[320,1],[339,1],[340,2],[390,2],[599,2],[600,3],[839,3],[840,4],[1024,4],[375,2]]){
    assert.equal(RecipeRowSource.columnsFor(width),n)
    data.setColumns(n)
    const rows=[]
    for(let i=0;i<data.totalCount();i++)for(let j=0;j<n && i*n+j<all.length;j++)rows.push(data.at(i,j))
    assert.deepEqual(ids(rows),ids(all))
  }
  assert.equal(reloads,5)
})
test('cached pantry search agrees with direct matches across the catalog',()=>{
  for(const text of ['鸡蛋 土豆 番茄 米饭 青椒','姜 葱 蒜','鸡胸肉 牛腩 内酯豆腐','马铃薯 番茄 西红柿','鸡翅中']){
    const owned=IngredientMatcher.parseOwned(text)
    const result=new Map(query('',{ownedText:text}).map(m=>[m.recipe.id,m]))
    for(const r of all){
      const mains=IngredientMatcher.mainIngredientNames(r)
      const missing=mains.filter(food=>!owned.some(x=>IngredientMatcher.matchesOne(x,food)))
      if(missing.length===mains.length) assert(!result.has(r.id))
      else assert.deepEqual(result.get(r.id).missingMains,missing,r.id)
    }
  }
})
test('mixed legacy units do not create duplicate keys or couple checkboxes',()=>{
  const {models,saved}=mockStore('ShoppingListStore')
  saved.set('shoppingItems',JSON.stringify(['克','g'].map(unit=>({name:'面粉',amount:20,unit,amountText:'20'+unit,fromRecipe:'旧菜谱',checked:false}))))
  const store=new models.ShoppingListStore()
  store.load({})
  store.addManual('面粉 10克')
  const items=store.getItems()
  assert.equal(new Set(items.map(x=>x.key())).size,2)
  assert.equal(items.reduce((n,i)=>n+i.amount,0),50)
  store.setChecked(items[0].key(),true)
  assert.equal(store.getItems().filter(i=>i.checked).length,1)
})
test('explicit additive amounts are summed without treating fractions as whole numbers',()=>{
  assert.equal(ShoppingListStore.parseIngredient('米酒 10 + 25 ml').amountText,'35ml')
  assert.equal(ShoppingListStore.parseIngredient('洋葱 1/2个').amount,-1)
})
console.log(checks+' tests passed')
