"""Synthetic data only. Usage: python3 Tests/fixture.py /empty/test/directory"""
import sys, pathlib, sqlite3, json
base=pathlib.Path(sys.argv[1])
root=base/"codex"
root.mkdir(exist_ok=False,parents=True)
a,b,c=["10000000-0000-7000-a000-00000000000"+n for n in "123"]
with sqlite3.connect(root/".codex-global-state.sqlite") as db:
    db.execute("create table settings (scope text,key text,value text)")
    db.execute("insert into settings values('local','desktop-last-route-v1',?)",(json.dumps({"route":"/local/"+a}),))
    db.execute("insert into settings values('global','electron-main-window-bounds',?)",(json.dumps({"x":40,"y":40,"width":900,"height":790}),))
with sqlite3.connect(root/"state_5.sqlite") as db:
    db.execute("create table threads (id text,name text,title text,updated_at_ms int,creator_user_id text,creator_account_id text,source text,archived int,attached_thread_parent_id text,recency_at_ms int)")
    for i,(id,title) in enumerate([(a,'概率论复习 · 条件概率与贝叶斯公式'),(b,'数组与排序 · 算法复习'),(c,'已归档')]):
        db.execute("insert into threads values(?,?,?,?,'','','vscode',?,null,?)",(id,title,title,i,int(i==2),i))
with sqlite3.connect(root/"thread_history_1.sqlite") as db:
    db.execute("create table thread_turns (thread_id text,turn_id text,status text)")
    db.execute("create table thread_items (thread_id text, turn_id text, rollout_ordinal int, item_type text, item_json text)")
    k=0
    def item(thread,turn,kind,**kw):
        global k
        k+=1
        db.execute("insert into thread_items values(?,?,?,?,?)",(thread,turn,k,kind,json.dumps({"type":kind,**kw})))
    def record(thread,t,q,answer):
        db.execute("insert into thread_turns values(?,?,?)",(thread,t,'completed'))
        item(thread,t,"userMessage",content=[{"type":"text","text":q},{"type":"image","url":"SECRET_IMAGE"}])
        item(thread,t,"agentMessage",phase="commentary",text="TASK_PROGRESS")
        item(thread,t,"commandExecution",text="SECRET_TOOL")
        item(thread,t,"reasoning",text="SECRET_DETAIL")
        item(thread,t,"agentMessage",phase="final_answer",text=answer)
        item(thread,t,"agentMessage",phase="final_answer",text="SECRET_HIDDEN",moderation={"display":{"mode":"hide"}})
    record(a,"t1","什么是条件概率？","在事件 B 已经发生的条件下，事件 A 发生的概率记为 $P(A|B)$。\n\n例如，已知抽到红色的牌，问它是红桃的概率。")
    record(a,"t2","如何用贝叶斯公式更新一个判断？","先有一个初步的判断，得到新证据后，再用贝叶斯公式更新概率。\n\n$$P(A|B)=\\frac{P(B|A)P(A)}{P(B)}$$\n\n例如，看到地面湿了，判断昨夜下过雨的概率。")
    record(b,"b1","二分查找有什么前提？","输入数组必须有序。")
    record(b,"b2","怎么看数组长度？","不同语言提供不同的长度属性。")
    record(b,"b3","这节课的练习有哪些？",
           "## 4.6 下标复习\n\n" + "数组的下标从 0 开始，长度为 n 的数组最后一项的下标是 n−1。" * 4
           + "\n\n## 4.7 萤火虫练习\n\n用 Selection Sort（选择排序）给 [5, 2, 4, 1] 升序排列。每轮从未排好部分找到最小的元素，与未排好部分的第一个元素交换。"
           + "\n\n```java\nint[] values = {5, 2, 4, 1};\n```")
    for i in range(4,9):
        record(b,"b"+str(i),f"第 {i} 道填空练习","请写出取出第一个元素的表达式。")
    record(b,"b9","怎么检查数组越界？","检查下标是否小于零或大于等于数组长度。")
