#!/usr/bin/env python3
"""Build an interview-oriented algorithm RAG knowledge base from public Markdown."""

from __future__ import annotations

import json
import os
import re
import shutil
import stat
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from collections import Counter
from dataclasses import dataclass
from datetime import date
from pathlib import Path
from urllib.parse import quote

sys.dont_write_bytecode = True

SOURCES = (
    ("doocs/leetcode", "https://github.com/doocs/leetcode.git", "doocs_leetcode"),
    (
        "youngyangyang04/leetcode-master",
        "https://github.com/youngyangyang04/leetcode-master.git",
        "leetcode_master",
    ),
)

SOURCE_BRANCHES = {
    "doocs/leetcode": "main",
    "youngyangyang04/leetcode-master": "master",
}

COMMON_FOLLOWUPS = [
    "如何证明该解法不会漏解或重复计算？",
    "输入规模扩大后，时间和空间瓶颈分别在哪里？",
    "遇到空输入、重复元素、极端值时如何处理？",
]

TOPICS = {
    "array_string_interview.md": {
        "title": "数组与字符串算法面试专题",
        "keywords": ["数组", "字符串", "双指针", "滑动窗口", "array", "string", "two pointers", "sliding window"],
        "focus": [
            "下标、区间和边界定义，尤其是左闭右闭与左闭右开。",
            "双指针移动规则，以及为什么移动某一侧不会错过答案。",
            "滑动窗口中扩张、收缩与窗口合法性的维护。",
            "原地修改、覆盖写入和额外空间之间的取舍。",
            "字符串编码、字符计数、重复元素和空串等边界。",
        ],
        "patterns": [
            ("双指针删除或去重", "维护读指针与写指针，写指针只指向已确认的有效区域。", "时间 O(n)，空间 O(1)"),
            ("有序数组两数目标", "左右指针依据当前和与目标的大小单调收缩。", "时间 O(n)，空间 O(1)"),
            ("三数或多数组合", "排序后固定部分元素，将剩余问题降为双指针并处理去重。", "通常时间 O(n²)，空间取决于排序"),
            ("最短覆盖窗口", "右端扩张收集条件，满足后左端收缩，记录最优窗口。", "时间 O(n)，空间 O(k)"),
            ("最长无重复子串", "用映射记录字符最近位置，左边界只向右移动。", "时间 O(n)，空间 O(k)"),
            ("区间合并与覆盖", "排序后比较当前区间与结果末尾，决定合并或追加。", "时间 O(n log n)，空间 O(n)"),
            ("矩阵边界模拟", "维护上下左右边界，每轮处理后检查边界是否交叉。", "时间 O(mn)，空间 O(1)"),
            ("字符串模式匹配", "明确朴素匹配与前缀函数等优化方案的适用场景。", "朴素 O(nm)，优化可到 O(n+m)"),
        ],
        "template": """def sliding_window(nums, valid):
    left = 0
    state = {}
    best = None
    for right, value in enumerate(nums):
        # 将 value 加入窗口并更新 state
        while valid(state):
            best = update(best, left, right)
            # 移除 nums[left] 并更新 state
            left += 1
    return best""",
        "errors": ["窗口满足条件后忘记持续收缩。", "排序后仍使用原下标却未保留映射。", "边界更新顺序错误导致越界或漏解。"],
    },
    "linked_list_interview.md": {
        "title": "链表算法面试专题",
        "keywords": ["链表", "快慢指针", "反转链表", "linked list", "listnode"],
        "focus": [
            "指针重连前保存后继节点，避免丢失剩余链表。",
            "虚拟头节点对删除头节点和统一边界处理的价值。",
            "快慢指针的距离关系、环检测和中点定位。",
            "递归反转与迭代反转的栈空间差异。",
            "链表结构修改后的头尾、相交与环等不变量。",
        ],
        "patterns": [
            ("迭代反转链表", "使用 prev、cur、next 三个指针逐步翻转指向。", "时间 O(n)，空间 O(1)"),
            ("局部区间反转", "借助虚拟头节点定位区间前驱，再执行头插或局部反转。", "时间 O(n)，空间 O(1)"),
            ("合并有序链表", "比较当前节点并接到结果尾部，最后拼接剩余部分。", "时间 O(n+m)，空间 O(1)"),
            ("检测环及环入口", "快慢指针相遇后，让一个指针回到头部并同步前进。", "时间 O(n)，空间 O(1)"),
            ("链表中点", "慢指针一步、快指针两步，需先约定偶数长度时返回哪个中点。", "时间 O(n)，空间 O(1)"),
            ("删除倒数第 k 个节点", "快指针先走 k 步，随后快慢同步移动到待删节点前驱。", "时间 O(n)，空间 O(1)"),
            ("链表相交", "两指针遍历完各自链表后切换到另一条链表，消除长度差。", "时间 O(n+m)，空间 O(1)"),
            ("复制带随机指针链表", "可用映射两遍复制，或穿插节点实现常数额外空间。", "时间 O(n)，空间 O(n) 或 O(1)"),
        ],
        "template": """def reverse_list(head):
    prev, cur = None, head
    while cur:
        nxt = cur.next
        cur.next = prev
        prev, cur = cur, nxt
    return prev""",
        "errors": ["修改 cur.next 前没有保存 nxt。", "删除节点时遗漏头节点边界。", "快指针访问 next.next 前未检查空指针。"],
    },
    "hash_table_interview.md": {
        "title": "哈希表算法面试专题",
        "keywords": ["哈希", "散列", "映射", "计数", "hash", "map", "set"],
        "focus": [
            "哈希表用空间换时间的核心取舍。",
            "键的设计：原值、规范化字符串、频率向量或组合状态。",
            "哈希冲突、负载因子和最坏复杂度意识。",
            "计数、去重、索引映射和分组四类常见用途。",
            "遍历顺序与先查后存、先存后查之间的语义差异。",
        ],
        "patterns": [
            ("两数目标", "遍历时查询补数是否已出现，再记录当前值与位置。", "时间 O(n)，空间 O(n)"),
            ("字符或元素频率统计", "用计数映射比较频率或找到最大、最小频率元素。", "时间 O(n)，空间 O(k)"),
            ("异位词分组", "将排序结果或固定长度频率向量作为规范化键。", "时间 O(n·m log m) 或 O(nm)"),
            ("最长连续序列", "用集合判定序列起点，只从没有前驱的元素向后扩展。", "期望时间 O(n)，空间 O(n)"),
            ("前缀状态计数", "记录前缀值首次出现或出现次数，将区间条件转为状态匹配。", "时间 O(n)，空间 O(n)"),
            ("去重与判重", "根据是否需要顺序、次数或索引选择 set 或 map。", "期望时间 O(n)，空间 O(n)"),
            ("缓存结构", "哈希表负责 O(1) 定位，链表或其他结构负责维护顺序。", "操作期望 O(1)，空间 O(capacity)"),
            ("自定义复合键", "将多维状态转为不可变元组，避免字符串拼接歧义。", "取决于状态构造成本"),
        ],
        "template": """def count_by_key(items, key_fn):
    counts = {}
    for item in items:
        key = key_fn(item)
        counts[key] = counts.get(key, 0) + 1
    return counts""",
        "errors": ["先写入再查询导致元素与自己配对。", "复合键存在歧义或使用了不可哈希对象。", "忽略哈希最坏情况与内存占用。"],
    },
    "stack_queue_interview.md": {
        "title": "栈与队列算法面试专题",
        "keywords": ["栈", "队列", "括号", "queue", "stack", "deque"],
        "focus": [
            "LIFO 与 FIFO 对问题处理顺序的影响。",
            "用栈保存未完成状态、用队列维护待处理层次。",
            "双栈实现队列与双队列实现栈的摊还分析。",
            "括号、表达式与路径简化中的匹配不变量。",
            "双端队列在窗口和层序遍历中的应用。",
        ],
        "patterns": [
            ("括号匹配", "遇到左括号入栈，遇到右括号检查并弹出对应左括号。", "时间 O(n)，空间 O(n)"),
            ("表达式求值", "用操作数栈与运算符规则处理优先级和括号。", "时间 O(n)，空间 O(n)"),
            ("路径规范化", "按分隔符扫描，用栈处理普通目录、当前目录和上级目录。", "时间 O(n)，空间 O(n)"),
            ("用栈实现队列", "输入栈负责写入，输出栈为空时一次性转移。", "操作摊还 O(1)，空间 O(n)"),
            ("用队列实现栈", "每次入队后旋转已有元素，保证队首是最新元素。", "push O(n)，pop O(1)"),
            ("层序遍历", "队列按层处理，先记录当前层节点数量。", "时间 O(n)，空间 O(width)"),
            ("最近请求或历史状态", "队列淘汰过期数据，栈支持撤销或回退。", "通常摊还 O(1)"),
            ("双端队列窗口维护", "队首淘汰过期元素，队尾移除不再可能成为答案的元素。", "时间 O(n)，空间 O(k)"),
        ],
        "template": """from collections import deque

def bfs_by_level(root):
    queue = deque([root]) if root else deque()
    while queue:
        level_size = len(queue)
        for _ in range(level_size):
            node = queue.popleft()
            # 处理 node，并将下一层节点加入 queue""",
        "errors": ["弹栈或出队前未判断空结构。", "层序遍历中动态使用 len(queue) 导致层次混乱。", "只会描述最坏复杂度，忽略双栈队列的摊还复杂度。"],
    },
    "binary_tree_interview.md": {
        "title": "二叉树算法面试专题",
        "keywords": ["二叉树", "bst", "树遍历", "binary tree", "tree"],
        "focus": [
            "前序、中序、后序遍历分别适合解决什么信息依赖。",
            "递归函数返回值与当前节点需要完成的任务。",
            "BST 的有序性、重复值策略和边界约束。",
            "自顶向下与自底向上的树形 DP 差异。",
            "递归深度、树高和最坏退化链表的风险。",
        ],
        "patterns": [
            ("树的深度与高度", "后序汇总左右子树高度，自顶向下可携带当前深度。", "时间 O(n)，空间 O(h)"),
            ("层序与锯齿遍历", "BFS 按层处理，根据层号决定输出方向。", "时间 O(n)，空间 O(width)"),
            ("验证 BST", "递归传递允许区间，或检查中序序列严格递增。", "时间 O(n)，空间 O(h)"),
            ("最近公共祖先", "后序判断目标分布；BST 可利用大小关系定向搜索。", "时间 O(n) 或 O(h)，空间 O(h)"),
            ("路径和与路径记录", "DFS 携带剩余值或当前路径，回溯恢复状态。", "时间 O(n)，空间 O(h)"),
            ("序列化与反序列化", "遍历时显式记录空节点，保证结构可唯一恢复。", "时间 O(n)，空间 O(n)"),
            ("构造二叉树", "利用遍历序列中根节点位置切分左右子树。", "优化后时间 O(n)，空间 O(n)"),
            ("树形动态规划", "每个节点返回多个状态，由父节点组合得到最优解。", "时间 O(n)，空间 O(h)"),
        ],
        "template": """def postorder(root):
    if root is None:
        return base_state()
    left = postorder(root.left)
    right = postorder(root.right)
    return merge(root, left, right)""",
        "errors": ["递归函数语义不清，返回节点、布尔值和数值混用。", "验证 BST 只比较父子节点而忽略整棵子树约束。", "未说明退化树会导致递归栈 O(n)。"],
    },
    "graph_search_interview.md": {
        "title": "图搜索算法面试专题",
        "keywords": ["图", "dfs", "bfs", "岛屿", "最短路", "拓扑", "graph", "dijkstra"],
        "focus": [
            "邻接表、邻接矩阵和隐式图的建模选择。",
            "DFS 与 BFS 的访问顺序、空间消耗和适用问题。",
            "visited 的标记时机，防止重复入队或递归环。",
            "无权最短路、带权最短路与负权边的算法边界。",
            "拓扑排序、入度和有向环检测。",
        ],
        "patterns": [
            ("网格岛屿与连通块", "将网格单元视为节点，从未访问陆地开始 DFS/BFS 染色。", "时间 O(mn)，空间 O(mn)"),
            ("无权最短路径", "BFS 按距离层扩展，节点首次访问即得到最短距离。", "时间 O(V+E)，空间 O(V)"),
            ("带权非负最短路", "使用优先队列每次扩展当前距离最小的节点，并松弛边。", "时间 O((V+E) log V)，空间 O(V+E)"),
            ("拓扑排序", "统计入度，将入度为零节点入队并逐步删除出边。", "时间 O(V+E)，空间 O(V)"),
            ("有向图环检测", "DFS 使用三色状态，或根据拓扑排序处理节点数判断。", "时间 O(V+E)，空间 O(V)"),
            ("多源 BFS", "将所有起点同时入队，从多个源并行向外扩展。", "时间 O(V+E)，空间 O(V)"),
            ("状态空间搜索", "将局面编码为节点，转移操作视为边，并设计 visited 键。", "取决于状态数量与转移数"),
            ("图的复制", "遍历原图并用映射保存原节点到新节点的对应关系。", "时间 O(V+E)，空间 O(V)"),
        ],
        "template": """from collections import deque

def bfs(start, neighbors):
    queue = deque([start])
    visited = {start}
    while queue:
        node = queue.popleft()
        for nxt in neighbors(node):
            if nxt not in visited:
                visited.add(nxt)  # 入队时标记
                queue.append(nxt)""",
        "errors": ["出队后才标记 visited，导致节点重复入队。", "对负权图错误使用 Dijkstra。", "网格搜索未检查边界或修改输入却未说明。"],
    },
    "backtracking_interview.md": {
        "title": "回溯算法面试专题",
        "keywords": ["回溯", "排列", "组合", "子集", "剪枝", "backtracking"],
        "focus": [
            "选择列表、当前路径和终止条件三要素。",
            "递归进入前做选择、返回后撤销选择。",
            "组合与排列在起始下标和 used 数组上的差异。",
            "排序、同层去重和树枝去重的区别。",
            "可行性剪枝、最优性剪枝与复杂度上界。",
        ],
        "patterns": [
            ("子集枚举", "每到一个节点都可记录路径，再从后续元素继续选择。", "时间 O(2^n)，空间 O(n)"),
            ("组合选择", "使用 start 限制后续选择范围，并根据剩余数量剪枝。", "时间与组合数相关，空间 O(k)"),
            ("排列生成", "使用 used 标记已选元素，每层可从所有未使用元素选择。", "时间 O(n·n!)，空间 O(n)"),
            ("含重复元素去重", "先排序，同一层跳过相同且前一个未被本层使用的元素。", "取决于唯一解数量"),
            ("棋盘放置", "逐行或逐格决策，用集合快速判断冲突并剪枝。", "通常指数级"),
            ("分割字符串", "枚举切割位置，满足局部条件后递归处理剩余部分。", "通常时间 O(2^n)"),
            ("目标和组合", "维护剩余目标，排序后可在超过目标时提前终止。", "指数级，剪枝改善实际性能"),
            ("搜索最优方案", "维护当前代价与全局最优界，无法改进时提前返回。", "最坏指数级"),
        ],
        "template": """def backtrack(path, choices):
    if is_complete(path):
        results.append(path.copy())
        return
    for choice in choices:
        if not is_valid(path, choice):
            continue
        path.append(choice)
        backtrack(path, next_choices(choices, choice))
        path.pop()""",
        "errors": ["记录结果时没有复制 path。", "同层去重与同一树枝去重条件混淆。", "撤销状态不完整导致后续分支被污染。"],
    },
    "dynamic_programming_interview.md": {
        "title": "动态规划算法面试专题",
        "keywords": ["动态规划", "dp", "背包", "子序列", "区间 dp", "dynamic programming"],
        "focus": [
            "状态定义必须包含足以描述子问题的信息。",
            "从最后一步或选择关系推导状态转移。",
            "初始化、无效状态和遍历顺序共同保证可达性。",
            "记忆化搜索与递推 DP 的等价关系和适用差异。",
            "滚动数组与状态压缩前必须确认依赖方向。",
        ],
        "patterns": [
            ("线性序列 DP", "定义以位置 i 结尾或处理前 i 个元素的最优状态。", "通常时间 O(n)，空间 O(n) 可压缩"),
            ("0/1 背包", "每件物品只能选一次，压缩后容量必须逆序遍历。", "时间 O(nC)，空间 O(C)"),
            ("完全背包", "物品可重复选择，压缩后容量通常正序遍历。", "时间 O(nC)，空间 O(C)"),
            ("最长公共或递增子序列", "明确状态是前缀范围还是以某位置结尾。", "常见时间 O(n²) 或 O(nm)"),
            ("路径计数与最小代价", "网格状态由上方、左方等前驱状态转移而来。", "时间 O(mn)，空间可压缩"),
            ("区间 DP", "按区间长度递增枚举，再枚举分割点组合子区间。", "常见时间 O(n³)，空间 O(n²)"),
            ("状态机 DP", "为不同阶段或持有状态定义维度，明确合法状态转移。", "通常时间 O(n·状态数)"),
            ("树形 DP", "每个节点返回若干选择状态，由子节点结果组合。", "时间 O(n)，空间 O(h)"),
        ],
        "template": """def knapsack_01(weights, values, capacity):
    dp = [0] * (capacity + 1)
    for weight, value in zip(weights, values):
        for cap in range(capacity, weight - 1, -1):
            dp[cap] = max(dp[cap], dp[cap - weight] + value)
    return dp[capacity]""",
        "errors": ["状态定义含糊，转移式中的下标含义不一致。", "0/1 背包容量正序遍历导致物品被重复选择。", "压缩状态后覆盖了本轮仍需使用的旧状态。"],
    },
    "greedy_interview.md": {
        "title": "贪心算法面试专题",
        "keywords": ["贪心", "区间调度", "greedy"],
        "focus": [
            "局部最优选择必须能推出全局最优。",
            "交换论证、反证法和不变量是常见正确性证明。",
            "排序规则决定贪心选择顺序。",
            "区间问题中按起点、终点排序的语义差异。",
            "无法证明贪心性质时应转向 DP 或搜索。",
        ],
        "patterns": [
            ("最多不重叠区间", "按结束时间升序选择，给后续区间留下最大空间。", "时间 O(n log n)，空间 O(1)"),
            ("合并与覆盖区间", "排序后维护当前覆盖边界，连续扫描决策。", "时间 O(n log n)，空间 O(n)"),
            ("跳跃可达性", "维护当前能到达的最远位置，发现下标超界即失败。", "时间 O(n)，空间 O(1)"),
            ("最少跳跃次数", "按层维护当前边界与下一层最远边界。", "时间 O(n)，空间 O(1)"),
            ("资源分配", "排序双方需求与资源，用最小可满足资源匹配当前需求。", "时间 O(n log n)，空间视排序而定"),
            ("重排与相邻代价", "寻找可交换的局部结构，并证明排序后的选择不劣。", "通常 O(n log n)"),
            ("买卖时机收益", "将可独立获得的正增量累加，或维护历史最优价格。", "时间 O(n)，空间 O(1)"),
            ("构造字典序最优", "每步选择当前可行的最优字符，同时保证剩余部分仍可完成。", "取决于可行性检查成本"),
        ],
        "template": """def select_intervals(intervals):
    intervals.sort(key=lambda item: item[1])
    chosen, end = [], float("-inf")
    for start, finish in intervals:
        if start >= end:
            chosen.append((start, finish))
            end = finish
    return chosen""",
        "errors": ["只给出直觉而无法证明局部最优可扩展。", "区间排序字段选错。", "在存在全局依赖时仍强行使用贪心。"],
    },
    "binary_search_interview.md": {
        "title": "二分查找算法面试专题",
        "keywords": ["二分", "binary search", "查找边界"],
        "focus": [
            "单调性是二分的前提，不局限于有序数组。",
            "搜索区间定义决定循环条件和边界更新。",
            "寻找第一个满足条件或最后一个满足条件的通用写法。",
            "二分答案需要可判定函数具有单调性。",
            "整数溢出、浮点精度和终止条件。",
        ],
        "patterns": [
            ("精确查找", "比较中点与目标并缩小搜索区间。", "时间 O(log n)，空间 O(1)"),
            ("第一个不小于目标", "维护左闭右开区间，满足条件时收缩右边界。", "时间 O(log n)，空间 O(1)"),
            ("最后一个不大于目标", "寻找边界后检查候选位置是否合法。", "时间 O(log n)，空间 O(1)"),
            ("旋转有序数组", "每轮判断哪一侧有序，再决定目标所在区间。", "时间 O(log n)，重复元素可能退化"),
            ("局部峰值", "根据中点与相邻元素的趋势选择仍包含峰值的一侧。", "时间 O(log n)，空间 O(1)"),
            ("二分最小可行答案", "设计 can(answer)，寻找第一个可行值。", "O(log R · check)"),
            ("二分最大可行答案", "设计可行性谓词，寻找最后一个可行值。", "O(log R · check)"),
            ("浮点二分", "固定迭代次数或按精度终止，避免等值判断。", "O(log(范围/精度))"),
        ],
        "template": """def lower_bound(nums, target):
    left, right = 0, len(nums)  # [left, right)
    while left < right:
        mid = left + (right - left) // 2
        if nums[mid] >= target:
            right = mid
        else:
            left = mid + 1
    return left""",
        "errors": ["区间定义与循环条件混用导致死循环。", "二分答案没有证明判定函数单调。", "返回边界后忘记检查是否越界或确实命中。"],
    },
    "sorting_interview.md": {
        "title": "排序算法面试专题",
        "keywords": ["排序", "归并", "快排", "堆排", "sort", "quicksort", "merge sort"],
        "focus": [
            "比较排序的 O(n log n) 下界与非比较排序条件。",
            "稳定性、原地性和最坏复杂度的取舍。",
            "分治、分区、合并三个核心过程。",
            "随机化和三路分区对重复元素与退化输入的改善。",
            "排序作为后续双指针、区间或贪心算法的预处理。",
        ],
        "patterns": [
            ("快速排序", "选择枢轴并分区，递归处理两侧；随机化降低退化概率。", "平均 O(n log n)，最坏 O(n²)"),
            ("归并排序", "递归排序两半，再线性合并有序结果。", "时间 O(n log n)，空间 O(n)"),
            ("堆排序", "建堆后反复交换堆顶并下沉恢复堆。", "时间 O(n log n)，空间 O(1)"),
            ("稳定排序选择", "有稳定性要求时优先归并或稳定库排序。", "取决于具体算法"),
            ("TopK 与部分排序", "只维护 k 个候选，无需对全部元素完全排序。", "常见 O(n log k)"),
            ("逆序对统计", "在归并过程中统计跨左右区间的逆序关系。", "时间 O(n log n)，空间 O(n)"),
            ("颜色或分类排序", "有限类别可使用计数、双指针或三路分区。", "时间 O(n)，空间 O(1) 或 O(k)"),
            ("外部排序思路", "分块排序后多路归并，适合数据无法全部载入内存。", "I/O 成本为主要瓶颈"),
        ],
        "template": """def merge_sort(nums):
    if len(nums) <= 1:
        return nums
    mid = len(nums) // 2
    left = merge_sort(nums[:mid])
    right = merge_sort(nums[mid:])
    return merge(left, right)""",
        "errors": ["只背平均复杂度，忽略快排最坏情况。", "混淆稳定排序和原地排序。", "分区边界处理错误导致无限递归。"],
    },
    "heap_interview.md": {
        "title": "堆与优先队列算法面试专题",
        "keywords": ["堆", "优先队列", "topk", "heap", "priority queue"],
        "focus": [
            "堆只保证堆顶最值，不保证整体有序。",
            "大根堆与小根堆选择取决于保留哪一侧候选。",
            "建堆 O(n) 与逐个插入 O(n log n) 的区别。",
            "TopK、流式数据和多路归并是高频场景。",
            "惰性删除和辅助映射处理堆中任意元素删除。",
        ],
        "patterns": [
            ("第 k 大或第 k 小", "维护大小为 k 的反向堆，堆顶是当前答案边界。", "时间 O(n log k)，空间 O(k)"),
            ("高频元素 TopK", "先统计频率，再用堆维护最优 k 个候选。", "时间 O(n log k)，空间 O(n)"),
            ("合并多个有序序列", "堆中保存每个序列当前最小元素，弹出后推进对应序列。", "时间 O(N log k)，空间 O(k)"),
            ("数据流中位数", "大根堆保存较小一半，小根堆保存较大一半并维持平衡。", "插入 O(log n)，查询 O(1)"),
            ("任务调度", "按可执行时间、优先级或收益组织候选任务。", "通常 O(n log n)"),
            ("网格或图最小代价扩展", "优先队列每次取当前代价最小状态。", "取决于状态与边数量"),
            ("滑动窗口中位数", "双堆加惰性删除，维护窗口内两半数据。", "时间 O(n log k)，空间 O(k)"),
            ("堆排序", "原地建堆后反复取出堆顶并恢复堆。", "时间 O(n log n)，空间 O(1)"),
        ],
        "template": """import heapq

def top_k_largest(nums, k):
    heap = []
    for value in nums:
        if len(heap) < k:
            heapq.heappush(heap, value)
        elif value > heap[0]:
            heapq.heapreplace(heap, value)
    return heap""",
        "errors": ["求第 k 大却错误维护大根堆导致空间或逻辑复杂。", "认为堆遍历结果是有序的。", "忘记说明 Python heapq 是小根堆。"],
    },
    "prefix_sum_interview.md": {
        "title": "前缀和与差分算法面试专题",
        "keywords": [
            "前缀和",
            "差分",
            "区间和",
            "prefix sum",
            "difference array",
            "range sum",
            "subarray sum",
            "prefix score",
            "left and right sum",
        ],
        "focus": [
            "前缀状态将区间查询转为两个前缀之差。",
            "一维、二维前缀和的索引与容斥关系。",
            "前缀和配合哈希表处理任意区间条件。",
            "差分数组将批量区间更新转为端点修改。",
            "溢出、负数和前缀零状态的初始化。",
        ],
        "patterns": [
            ("静态区间和", "构建多一位的前缀数组，区间和由两个前缀相减。", "预处理 O(n)，查询 O(1)"),
            ("和为目标的子数组计数", "统计此前出现过的 prefix-target 前缀值数量。", "时间 O(n)，空间 O(n)"),
            ("最长满足条件区间", "记录前缀状态首次出现位置，最大化距离。", "时间 O(n)，空间 O(n)"),
            ("奇偶或余数状态", "将前缀值取模，用相同余数表示区间满足整除条件。", "时间 O(n)，空间 O(k)"),
            ("二维矩形区域和", "用四个前缀值按容斥计算任意矩形和。", "预处理 O(mn)，查询 O(1)"),
            ("批量区间增量", "差分数组在左端加、右端后一位减，最后求前缀恢复。", "更新 O(1)，恢复 O(n)"),
            ("航班或日程容量", "用差分记录区间变化，扫描前缀验证容量限制。", "时间 O(n+q)，空间 O(n)"),
            ("前缀积或其他可逆状态", "仅在运算可逆或可通过左右前缀组合时使用。", "通常 O(n)"),
        ],
        "template": """def subarray_sum_count(nums, target):
    counts = {0: 1}
    prefix = answer = 0
    for value in nums:
        prefix += value
        answer += counts.get(prefix - target, 0)
        counts[prefix] = counts.get(prefix, 0) + 1
    return answer""",
        "errors": ["没有初始化前缀状态 0，漏掉从下标 0 开始的区间。", "区间端点和前缀数组下标错一位。", "数组含负数时错误使用只增不减的滑动窗口。"],
    },
    "monotonic_stack_interview.md": {
        "title": "单调栈与单调队列算法面试专题",
        "keywords": [
            "单调栈",
            "单调队列",
            "monotonic stack",
            "monotonic queue",
            "next greater",
            "daily temperatures",
            "stock span",
            "subarray minimum",
            "largest rectangle",
            "下一个更大元素",
            "每日温度",
            "柱状图",
            "接雨水",
        ],
        "focus": [
            "单调结构维护尚未确定答案的候选元素。",
            "弹出条件决定寻找更大、更小、严格或非严格关系。",
            "元素通常只入栈出栈一次，因此整体可达 O(n)。",
            "保存值还是保存下标取决于是否需要距离和过期判断。",
            "重复元素的比较符号会直接影响边界归属。",
        ],
        "patterns": [
            ("下一个更大元素", "维护递减栈，遇到更大元素时为栈顶结算答案。", "时间 O(n)，空间 O(n)"),
            ("下一个更小元素", "维护递增栈，按题意决定严格或非严格弹出。", "时间 O(n)，空间 O(n)"),
            ("每日温度或等待天数", "栈保存下标，弹出时用当前下标计算距离。", "时间 O(n)，空间 O(n)"),
            ("柱状图最大矩形", "用递增栈确定每个高度可延伸的左右边界。", "时间 O(n)，空间 O(n)"),
            ("接雨水", "递减栈在形成凹槽时结算宽度与有效高度。", "时间 O(n)，空间 O(n)"),
            ("滑动窗口最大值", "双端队列维护递减下标，队首是窗口最大值。", "时间 O(n)，空间 O(k)"),
            ("子数组最值贡献", "计算每个元素作为最小值或最大值的左右边界与贡献次数。", "时间 O(n)，空间 O(n)"),
            ("循环数组的下一个更大值", "遍历两轮下标模拟循环，但只在首轮入栈。", "时间 O(n)，空间 O(n)"),
        ],
        "template": """def next_greater(nums):
    answer = [-1] * len(nums)
    stack = []
    for i, value in enumerate(nums):
        while stack and nums[stack[-1]] < value:
            answer[stack.pop()] = value
        stack.append(i)
    return answer""",
        "errors": ["比较符号选择错误，重复值边界不一致。", "需要距离却只保存值。", "未解释为何 while 循环嵌套仍是 O(n)。"],
    },
    "union_find_interview.md": {
        "title": "并查集算法面试专题",
        "keywords": ["并查集", "连通性", "union find", "disjoint set"],
        "focus": [
            "并查集维护动态等价类和连通分量。",
            "find 查找代表元，union 合并两个集合。",
            "路径压缩与按秩或按大小合并共同保证近常数复杂度。",
            "并查集擅长连通性，不直接提供具体路径。",
            "离线处理和逆序添加可将删除问题转为合并问题。",
        ],
        "patterns": [
            ("无向图连通性", "为节点初始化集合，遍历边执行 union，查询时比较代表元。", "近似 O((V+E) α(V))"),
            ("冗余边与成环检测", "若边两端已在同一集合，加入该边会形成环。", "近似 O(E α(V))"),
            ("连通分量计数", "初始分量数为节点数，每次成功合并时减一。", "近似 O(E α(V))"),
            ("网格动态连通", "将二维坐标映射为一维节点，只合并有效邻居。", "近似 O(mn α(mn))"),
            ("账户或实体合并", "以共享属性连接实体，最后按代表元聚合数据。", "近似线性"),
            ("等式与约束可满足性", "先合并相等关系，再检查不等关系是否冲突。", "近似线性"),
            ("最小生成树 Kruskal", "边按权重排序，选择连接不同集合的边。", "时间 O(E log E)"),
            ("离线动态连通", "逆序恢复被删除节点或边，将删除操作转为 union。", "取决于操作数量，union 近常数"),
        ],
        "template": """class UnionFind:
    def __init__(self, n):
        self.parent = list(range(n))
        self.size = [1] * n

    def find(self, x):
        while x != self.parent[x]:
            self.parent[x] = self.parent[self.parent[x]]
            x = self.parent[x]
        return x

    def union(self, a, b):
        ra, rb = self.find(a), self.find(b)
        if ra == rb:
            return False
        if self.size[ra] < self.size[rb]:
            ra, rb = rb, ra
        self.parent[rb] = ra
        self.size[ra] += self.size[rb]
        return True""",
        "errors": ["union 时直接连接原节点而不是代表元。", "只做路径压缩却不解释按秩合并。", "需要输出路径时错误认为并查集能恢复路径。"],
    },
}


@dataclass
class SourceDocument:
    repository: str
    path: str
    title: str
    headings: list[str]
    methods: list[str]
    complexities: list[str]
    scores: dict[str, int]
    matched_keywords: dict[str, list[str]]
    content_length: int


def project_root() -> Path:
    return Path(__file__).resolve().parents[2]


def ensure_not_c_drive(root: Path) -> None:
    if root.drive.lower() == "c:":
        raise SystemExit("当前项目位于 C 盘，无法执行，因为用户要求不在 C 盘产生缓存。")


def configure_environment(root: Path) -> dict[str, Path]:
    base = root / ".tmp_kb_crawl"
    paths = {
        "base": base,
        "tmp": base / "tmp",
        "git": base / "git",
        "pip": base / "pip",
        "sources": base / "sources",
        "logs": base / "logs",
        "cache": base / "cache",
        "home": base / "home",
    }
    for path in paths.values():
        path.mkdir(parents=True, exist_ok=True)
    os.environ.update(
        {
            "TMPDIR": str(paths["tmp"]),
            "TEMP": str(paths["tmp"]),
            "TMP": str(paths["tmp"]),
            "PIP_CACHE_DIR": str(paths["pip"]),
            "XDG_CACHE_HOME": str(paths["cache"]),
            "GIT_CONFIG_GLOBAL": str(paths["git"] / "gitconfig"),
            "HOME": str(paths["home"]),
            "USERPROFILE": str(paths["home"]),
            "GIT_TERMINAL_PROMPT": "0",
            "PYTHONDONTWRITEBYTECODE": "1",
        }
    )
    return paths


def remove_tree(path: Path) -> None:
    """Remove a temporary tree, including read-only files on Windows."""

    def handle_readonly(function, target, _exc_info):
        os.chmod(target, stat.S_IWRITE)
        function(target)

    if path.exists():
        shutil.rmtree(path, onerror=handle_readonly)


EXTRA_TOPIC_KEYWORDS = {
    "array_string_interview.md": ["子数组", "子串", "窗口", "指针", "矩阵", "array", "string"],
    "linked_list_interview.md": ["链表", "listnode", "linked list", "cycle list"],
    "hash_table_interview.md": ["哈希表", "哈希集合", "字典", "计数", "hash table", "hashmap"],
    "stack_queue_interview.md": ["括号", "栈", "队列", "deque", "stack", "queue"],
    "binary_tree_interview.md": ["二叉树", "二叉搜索树", "前序", "中序", "后序", "bst", "binary tree"],
    "graph_search_interview.md": ["深度优先", "广度优先", "拓扑排序", "最短路径", "岛屿", "dfs", "bfs", "dijkstra"],
    "backtracking_interview.md": ["回溯", "排列", "组合", "子集", "剪枝", "n 皇后", "backtracking"],
    "dynamic_programming_interview.md": ["动态规划", "状态转移", "记忆化", "背包", "最长递增", "dynamic programming"],
    "greedy_interview.md": ["贪心", "区间调度", "greedy"],
    "binary_search_interview.md": ["二分查找", "二分答案", "lower_bound", "upper_bound", "binary search"],
    "sorting_interview.md": ["排序", "归并", "快速排序", "计数排序", "sort", "merge sort", "quicksort"],
    "heap_interview.md": ["优先队列", "最小堆", "最大堆", "top k", "heap", "priority queue"],
    "prefix_sum_interview.md": ["前缀和", "差分数组", "区间和", "prefix sum", "range sum", "subarray sum"],
    "monotonic_stack_interview.md": ["单调栈", "单调队列", "下一个更大", "每日温度", "柱状图", "monotonic"],
    "union_find_interview.md": ["并查集", "连通分量", "路径压缩", "union find", "disjoint set"],
}

TARGET_QUESTIONS_PER_TOPIC = 45
DOWNLOAD_WORKERS = 32


def request_bytes(url: str, timeout: int = 180, retries: int = 5) -> bytes:
    last_error: Exception | None = None
    for attempt in range(retries):
        try:
            request = urllib.request.Request(
                url,
                headers={
                    "Accept": "application/vnd.github+json",
                    "User-Agent": "algorithm-kb-builder",
                },
            )
            with urllib.request.urlopen(request, timeout=timeout) as response:
                return response.read()
        except Exception as error:  # Network failures need bounded retries.
            last_error = error
            if attempt + 1 < retries:
                time.sleep(min(2 ** attempt, 12))
    raise RuntimeError(f"Failed to download {url}: {last_error}")


def download_markdown_file(
    repo_name: str,
    branch: str,
    source_path: str,
    local_path: Path,
) -> tuple[str, int, str | None]:
    if local_path.exists() and local_path.stat().st_size:
        return source_path, local_path.stat().st_size, None
    url = (
        f"https://raw.githubusercontent.com/{repo_name}/{branch}/"
        f"{quote(source_path, safe='/')}"
    )
    try:
        content = request_bytes(url, timeout=120, retries=4)
        local_path.parent.mkdir(parents=True, exist_ok=True)
        local_path.write_bytes(content)
        return source_path, len(content), None
    except Exception as error:
        return source_path, 0, str(error)


def download_all_markdown(paths: dict[str, Path]) -> tuple[dict[str, Path], dict[str, dict]]:
    repositories: dict[str, Path] = {}
    download_stats: dict[str, dict] = {}
    for repo_name, _url, directory in SOURCES:
        branch = SOURCE_BRANCHES[repo_name]
        destination = paths["sources"] / directory
        remove_tree(destination)
        docs_dir = destination / "docs"
        docs_dir.mkdir(parents=True, exist_ok=True)

        tree_url = f"https://api.github.com/repos/{repo_name}/git/trees/{branch}?recursive=1"
        tree_payload = json.loads(request_bytes(tree_url, timeout=240).decode("utf-8"))
        if tree_payload.get("truncated"):
            raise RuntimeError(f"GitHub tree response is truncated for {repo_name}")
        entries = [
            item for item in tree_payload.get("tree", [])
            if item.get("type") == "blob" and item.get("path", "").lower().endswith(".md")
        ]
        manifest_items = [
            {
                "path": item["path"],
                "size": item.get("size", 0),
                "local": f"docs/{index:06d}.md",
            }
            for index, item in enumerate(entries)
        ]

        failures: list[dict[str, str]] = []
        downloaded_bytes = 0
        completed = 0
        with ThreadPoolExecutor(max_workers=DOWNLOAD_WORKERS) as executor:
            futures = {
                executor.submit(
                    download_markdown_file,
                    repo_name,
                    branch,
                    item["path"],
                    destination / item["local"],
                ): item
                for item in manifest_items
            }
            for future in as_completed(futures):
                source_path, size, error = future.result()
                completed += 1
                downloaded_bytes += size
                if error:
                    failures.append({"path": source_path, "error": error})
                if completed % 500 == 0 or completed == len(manifest_items):
                    print(f"[下载] {repo_name}: {completed}/{len(manifest_items)}")

        successful_paths = {
            item["path"]
            for item in manifest_items
            if (destination / item["local"]).exists()
        }
        successful_items = [
            item for item in manifest_items if item["path"] in successful_paths
        ]
        manifest = {
            "repository": repo_name,
            "branch": branch,
            "tree_url": tree_url,
            "tree_entries": len(tree_payload.get("tree", [])),
            "markdown_discovered": len(manifest_items),
            "markdown_downloaded": len(successful_items),
            "downloaded_bytes": downloaded_bytes,
            "failures": failures,
            "items": successful_items,
        }
        destination.joinpath("source_manifest.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        paths["logs"].joinpath(f"download_{directory}.json").write_text(
            json.dumps({key: value for key, value in manifest.items() if key != "items"}, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        repositories[repo_name] = destination
        download_stats[repo_name] = {
            "tree_entries": manifest["tree_entries"],
            "markdown_discovered": manifest["markdown_discovered"],
            "markdown_downloaded": manifest["markdown_downloaded"],
            "downloaded_bytes": manifest["downloaded_bytes"],
            "download_failures": len(failures),
        }
    return repositories, download_stats


def strip_markdown(text: str) -> str:
    text = re.sub(r"```.*?```", " ", text, flags=re.S)
    text = re.sub(r"!\[[^\]]*\]\([^)]+\)", " ", text)
    text = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", text)
    text = re.sub(r"<[^>]+>", " ", text)
    text = re.sub(r"https?://\S+", " ", text)
    text = re.sub(r"[`*_>#|\[\](){}]", " ", text)
    return re.sub(r"\s+", " ", text)


def clean_inline(text: str, limit: int = 160) -> str:
    return strip_markdown(text).strip(" -:：[]")[:limit]


def extract_title(repository: str, source_path: str, headings: list[str]) -> str:
    ignored = ("解法", "solution", "题目描述", "思路", "代码随想录")
    for heading in headings:
        cleaned = clean_inline(heading, 120)
        if cleaned and not cleaned.lower().startswith(ignored):
            return cleaned
    path = Path(source_path)
    fallback = path.parent.name if path.name.lower().startswith("readme") else path.stem
    fallback = re.sub(r"^\d+[.、_\-\s]*", "", fallback)
    return clean_inline(fallback, 120) or source_path


def keyword_count(text: str, keyword: str) -> int:
    if keyword.isascii() and len(keyword) <= 4:
        return len(re.findall(rf"(?<![a-z0-9]){re.escape(keyword)}(?![a-z0-9])", text))
    return text.count(keyword)


def topic_signals(source_path: str, title: str, headings: list[str], body: str) -> tuple[dict[str, int], dict[str, list[str]]]:
    path_title = f"{source_path} {title}".lower()
    heading_text = " ".join(headings).lower()
    body_text = strip_markdown(body[:80000]).lower()
    scores: dict[str, int] = {}
    matched: dict[str, list[str]] = {}
    for filename, topic in TOPICS.items():
        keywords = list(dict.fromkeys(topic["keywords"] + EXTRA_TOPIC_KEYWORDS.get(filename, [])))
        score = 0
        hits: list[str] = []
        for raw_keyword in keywords:
            keyword = raw_keyword.lower()
            path_hits = keyword_count(path_title, keyword)
            heading_hits = keyword_count(heading_text, keyword)
            body_hits = keyword_count(body_text, keyword)
            if path_hits or heading_hits or body_hits:
                hits.append(raw_keyword)
                score += path_hits * 10 + heading_hits * 5 + min(body_hits, 10)
        scores[filename] = score
        matched[filename] = hits[:6]
    return scores, matched


def is_question_candidate(repository: str, source_path: str) -> bool:
    lower = source_path.lower()
    name = Path(source_path).name.lower()
    if any(part in lower for part in ("/assets/", "/images/", "/img/", "/media/", "/.github/")):
        return False
    if repository == "doocs/leetcode":
        return name == "readme.md" and len(Path(source_path).parts) >= 3
    if not lower.startswith("problems/") or not lower.endswith(".md"):
        return False
    excluded = ("总结", "理论基础", "刷题路线", "周总结", "目录", "介绍", "图解")
    return not any(word in source_path for word in excluded)


def scan_markdown(repositories: dict[str, Path]) -> tuple[list[SourceDocument], dict[str, int]]:
    documents: list[SourceDocument] = []
    scan_counts: dict[str, int] = {}
    for repo_name, repo_root in repositories.items():
        manifest = json.loads(repo_root.joinpath("source_manifest.json").read_text(encoding="utf-8"))
        count = 0
        for item in manifest["items"]:
            source_path = item["path"]
            local_path = repo_root / item["local"]
            if not local_path.exists():
                continue
            count += 1
            if not is_question_candidate(repo_name, source_path):
                continue
            text = local_path.read_text(encoding="utf-8", errors="ignore")
            headings = [
                re.sub(r"\s+", " ", match.group(1)).strip()
                for match in re.finditer(r"(?m)^#{1,5}\s+(.+?)\s*$", text)
            ][:80]
            title = extract_title(repo_name, source_path, headings)
            if "\U0001f512" in title or title.lower() in {"readme", "算法模板", "solution", "解法"}:
                continue
            methods = [
                clean_inline(heading, 100)
                for heading in headings
                if re.search(r"解法|方法|思路|solution|algorithm|动态规划|贪心|二分|回溯", heading, re.I)
            ]
            methods = list(dict.fromkeys(item for item in methods if item))[:4]
            complexities = [
                clean_inline(match.group(0), 150)
                for match in re.finditer(
                    r"(?im)^(?:[-*]\s*)?(?:时间复杂度|空间复杂度|time complexity|space complexity).{0,140}$",
                    text,
                )
            ]
            complexities = list(dict.fromkeys(item for item in complexities if item))[:4]
            scores, matched = topic_signals(source_path, title, headings, text)
            documents.append(
                SourceDocument(
                    repository=repo_name,
                    path=source_path,
                    title=title,
                    headings=headings,
                    methods=methods,
                    complexities=complexities,
                    scores=scores,
                    matched_keywords=matched,
                    content_length=len(text),
                )
            )
        scan_counts[repo_name] = count
    return documents, scan_counts


def normalize_title(title: str) -> str:
    return re.sub(r"[^0-9a-z\u4e00-\u9fff]+", "", title.lower())


def select_sources(documents: list[SourceDocument], filename: str) -> list[SourceDocument]:
    scored: list[tuple[int, SourceDocument]] = []
    for document in documents:
        score = document.scores.get(filename, 0)
        if document.methods:
            score += 3
        if document.complexities:
            score += 2
        if score > 0:
            scored.append((score, document))
    scored.sort(key=lambda item: (-item[0], -item[1].content_length, item[1].repository, item[1].path))
    selected: list[SourceDocument] = []
    repo_counts = Counter()
    titles: set[str] = set()
    for _, document in scored:
        key = normalize_title(document.title)
        if not key or key in titles:
            continue
        if repo_counts[document.repository] >= 32:
            continue
        titles.add(key)
        selected.append(document)
        repo_counts[document.repository] += 1
        if len(selected) >= TARGET_QUESTIONS_PER_TOPIC:
            break
    return selected


def meaningful_terms(text: str) -> set[str]:
    stop_terms = {"算法", "问题", "数组", "序列", "元素", "处理", "方法", "状态", "结构"}
    terms = set(re.findall(r"[a-zA-Z][a-zA-Z0-9_+-]{2,}", text.lower()))
    for sequence in re.findall(r"[\u4e00-\u9fff]{2,}", text):
        terms.add(sequence)
        for width in (2, 3, 4):
            terms.update(
                sequence[index:index + width]
                for index in range(max(0, len(sequence) - width + 1))
            )
    return {term for term in terms if term not in stop_terms}


def choose_pattern(topic: dict, source: SourceDocument) -> tuple[str, str, str]:
    title_path = f"{source.title} {source.path}".lower()
    context = " ".join([*source.headings, *source.methods]).lower()
    ranked = []
    for index, pattern in enumerate(topic["patterns"]):
        name, approach, _complexity = pattern
        terms = meaningful_terms(f"{name} {approach}")
        score = sum(8 for term in terms if term in title_path)
        score += sum(3 for term in terms if term in context)
        ranked.append((score, -index, pattern))
    best_score, _index, best_pattern = max(ranked, key=lambda item: (item[0], item[1]))
    if best_score < 12:
        topic_name = topic["title"].replace("算法面试专题", "")
        return (
            f"{topic_name}通用建模",
            f"{topic['focus'][0]}先从约束、状态和目标判断具体题型，再选择可证明正确的实现。",
            "取决于最终选用的数据结构、状态数量和转移次数",
        )
    return best_pattern


def topic_markdown(filename: str, topic: dict, sources: list[SourceDocument], today: str) -> str:
    focus = "\n".join(f"{index}. {item}" for index, item in enumerate(topic["focus"], 1))
    types = "\n".join(
        f"### {index}. {name}\n\n{approach}\n\n复杂度参考：{complexity}。"
        for index, (name, approach, complexity) in enumerate(topic["patterns"], 1)
    )
    questions = []
    for index, source in enumerate(sources, 1):
        name, approach, fallback_complexity = choose_pattern(topic, source)
        method_signal = "、".join(source.methods) if source.methods else name
        complexity = "；".join(source.complexities) if source.complexities else fallback_complexity
        keywords = "、".join(source.matched_keywords.get(filename, [])[:5]) or name
        questions.append(
            f"""### Q{index:02d}. {source.title}

- **来源**：`{source.repository}` / `{source.path}`
- **面试问题**：请说明这道题如何建模、选择算法、证明正确性，并覆盖关键边界；不要直接背诵完整题解。
- **识别信号**：{keywords}。
- **方法线索**：{method_signal}。
- **回答思路**：先明确输入状态与目标，再围绕“{name}”建立不变量。{approach}结合源资料中的方法线索比较可行方案，并说明为什么选择最终方案。
- **复杂度**：{complexity}。
- **常见追问**：
  - 如果改用另一种方法，复杂度、实现难度和适用边界如何变化？
  - 如何证明算法不会漏解、重复计算或破坏关键不变量？
  - 空输入、重复值、极端规模或退化结构下如何处理？"""
        )
    errors = "\n".join(f"- {item}" for item in topic["errors"])
    source_lines = "\n".join(
        f"- `{source.repository}`：`{source.path}`（整理为：{source.title}）"
        for source in sources
    )
    return f"""---
title: {topic["title"]}
category: algorithm
source_repositories:
  - doocs/leetcode
  - youngyangyang04/leetcode-master
process_method: "公开 Markdown 资料提取 + 题型归纳 + 面试化整理"
license_note: "保留来源署名；不直接复制完整题面；按来源仓库要求处理"
updated_at: {today}
---

# {topic["title"]}

## 1. 面试考察重点

本专题强调候选人能否从输入特征识别算法模型、解释关键不变量、主动分析复杂度，并覆盖边界情况。面试回答应先给出可行方案，再说明优化路径和正确性依据。

## 2. 核心知识点

{focus}

## 3. 常见题型

{types}

## 4. 高频面试题

{chr(10).join(questions)}

## 5. 代码模板

以下模板只表达通用控制结构，面试时应根据题目补充状态更新、合法性判断和返回值。

```python
{topic["template"]}
```

## 6. 常见错误

{errors}
- 只给出代码而不解释不变量、边界和复杂度。
- 套用模板前没有验证题目是否满足对应算法前提。

## 7. 来源说明

本专题根据以下公开仓库的 Markdown 标题、标签、题型体系与复杂度信号进行归纳。正文为面试化摘要，不包含完整题面，也不大段复制原题解或代码。

{source_lines}

- `doocs/leetcode`：保留仓库署名，具体许可要求以源仓库 `LICENSE` 与说明为准。
- `youngyangyang04/leetcode-master`：保留仓库署名，具体许可要求以源仓库 `LICENSE` 与说明为准。
"""


def build_readme(output_dir: Path, today: str) -> None:
    rows = "\n".join(
        f"- [{topic['title']}](./{filename})"
        for filename, topic in TOPICS.items()
    )
    output_dir.joinpath("README.md").write_text(
        f"""# 算法面试专题知识库

更新时间：{today}

本目录将公开算法 Markdown 资料整理为适合 RAG 检索的面试知识单元。每篇专题包含考察重点、核心知识点、题型归纳、约 {TARGET_QUESTIONS_PER_TOPIC} 个来源可追溯的高频问答、通用代码模板、常见错误和来源路径。

## 使用方式

- 面试准备：按专题复习算法选择依据、正确性和复杂度。
- RAG 检索：真正内容文件均不以 README 命名，可被项目 `KnowledgeLoader` 加载。
- 版权边界：不复制完整题面，不大段复制题解，仅保留来源路径和面试化摘要。

## 专题列表

{rows}
""",
        encoding="utf-8",
    )


def build_source_index(
    output_path: Path,
    generated_sources: dict[str, list[SourceDocument]],
    scan_counts: dict[str, int],
    download_stats: dict[str, dict],
    candidate_count: int,
    today: str,
) -> None:
    rows = []
    for filename, sources in generated_sources.items():
        counts = Counter(source.repository for source in sources)
        rows.append(
            f"| `question_bank/algorithm_topics/{filename}` | "
            f"doocs/leetcode: {counts['doocs/leetcode']}；"
            f"leetcode-master: {counts['youngyangyang04/leetcode-master']} | "
            "标题/标签/路径/复杂度信号提取后进行题型归纳与面试化重写 |"
        )
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(
        f"""---
title: 算法面试知识库来源索引
category: source_index
updated_at: {today}
---

# 算法面试知识库来源索引

## 来源仓库

- `doocs/leetcode`：题目标签、题解思路、复杂度与通用代码结构的底座信号。
- `youngyangyang04/leetcode-master`：题型体系、学习路线、解题套路和面试分类信号。

## 扫描统计

- `doocs/leetcode`：扫描 {scan_counts.get('doocs/leetcode', 0)} 个 Markdown 文件。
- `youngyangyang04/leetcode-master`：扫描 {scan_counts.get('youngyangyang04/leetcode-master', 0)} 个 Markdown 文件。
- 总计：扫描 {sum(scan_counts.values())} 个 Markdown 文件。
- 可用于生成具体题目卡片的候选文档：{candidate_count} 个。
- 最终生成来源可追溯的问题卡片：{sum(len(items) for items in generated_sources.values())} 个。

## 获取方式

- `doocs/leetcode`：GitHub Git Trees API 获取完整目录，再从 raw.githubusercontent.com 下载全部 Markdown 正文；下载 {download_stats['doocs/leetcode']['markdown_downloaded']} 个，失败 {download_stats['doocs/leetcode']['download_failures']} 个。
- `youngyangyang04/leetcode-master`：GitHub Git Trees API 获取完整目录，再从 raw.githubusercontent.com 下载全部 Markdown 正文；下载 {download_stats['youngyangyang04/leetcode-master']['markdown_downloaded']} 个，失败 {download_stats['youngyangyang04/leetcode-master']['download_failures']} 个。

## 生成文件与来源路径数量

| 生成文件 | 来源路径数量 | 处理方式 |
| --- | ---: | --- |
{chr(10).join(rows)}

## 处理与版权说明

- 仅从公开 GitHub 仓库读取 Markdown 源文件，不抓取 LeetCode 官网、付费内容或网页 HTML。
- 不保留完整题面原文，不大段复制题解，不堆叠完整解题代码。
- 输出内容由标题、方法标题、复杂度信号、路径和题型结构重新归纳为面试知识。
- 所有专题末尾保留参考仓库和源文件路径；使用时应遵守各源仓库许可证与署名要求。

## 许可证与署名

- 来源仓库：<https://github.com/doocs/leetcode>
- 来源仓库：<https://github.com/youngyangyang04/leetcode-master>
- 本知识库保留仓库与源文件路径署名；许可证与再使用要求以各源仓库当前 `LICENSE` 和 README 说明为准。
""",
        encoding="utf-8",
    )


def validate_outputs(output_dir: Path, generated_sources: dict[str, list[SourceDocument]]) -> dict:
    failures: list[str] = []
    total_questions = 0
    for filename, sources in generated_sources.items():
        path = output_dir / filename
        text = path.read_text(encoding="utf-8")
        question_count = len(re.findall(r"(?m)^### Q\d+\.", text))
        total_questions += question_count
        if len(sources) < 30:
            failures.append(f"{filename}: only {len(sources)} source-backed questions")
        if question_count != len(sources):
            failures.append(f"{filename}: rendered {question_count}, expected {len(sources)}")
        if text.count("- **来源**：") != len(sources):
            failures.append(f"{filename}: source card count does not match")
        if text.count("- **常见追问**：") != len(sources):
            failures.append(f"{filename}: follow-up card count does not match")
        if "\U0001f512" in text:
            failures.append(f"{filename}: contains paid-content lock marker")
        for section in range(1, 8):
            if f"## {section}." not in text:
                failures.append(f"{filename}: missing section {section}")
        if "```python" not in text:
            failures.append(f"{filename}: missing Python template")
    if failures:
        raise RuntimeError("Knowledge base validation failed:\n" + "\n".join(failures))
    return {
        "topic_files": len(generated_sources),
        "total_source_backed_questions": total_questions,
        "minimum_questions_per_topic": min(len(items) for items in generated_sources.values()),
        "maximum_questions_per_topic": max(len(items) for items in generated_sources.values()),
    }


def build(root: Path, paths: dict[str, Path]) -> dict:
    repositories, download_stats = download_all_markdown(paths)
    documents, scan_counts = scan_markdown(repositories)
    output_dir = root / "knowledge_base" / "question_bank" / "algorithm_topics"
    output_dir.mkdir(parents=True, exist_ok=True)
    today = date.today().isoformat()
    generated_sources: dict[str, list[SourceDocument]] = {}
    for filename, topic in TOPICS.items():
        sources = select_sources(documents, filename)
        generated_sources[filename] = sources
        output_dir.joinpath(filename).write_text(
            topic_markdown(filename, topic, sources, today),
            encoding="utf-8",
        )
    build_readme(output_dir, today)
    source_index = root / "knowledge_base" / "source_index" / "algorithm_sources.md"
    build_source_index(
        source_index,
        generated_sources,
        scan_counts,
        download_stats,
        len(documents),
        today,
    )
    validation = validate_outputs(output_dir, generated_sources)
    summary = {
        "source_repositories": [item[0] for item in SOURCES],
        "temporary_source_root": str(paths["sources"].relative_to(root)),
        "scan_counts": scan_counts,
        "download_stats": download_stats,
        "scanned_markdown_total": sum(scan_counts.values()),
        "candidate_document_count": len(documents),
        "topic_file_count": len(TOPICS),
        "topic_files": list(TOPICS),
        "questions_per_topic": {
            filename: len(sources) for filename, sources in generated_sources.items()
        },
        "validation": validation,
        "knowledge_loader_files": [
            str((output_dir / filename).relative_to(root))
            for filename in TOPICS
        ] + [str(source_index.relative_to(root))],
        "readme_skipped_by_loader": str((output_dir / "README.md").relative_to(root)),
        "source_index": str(source_index.relative_to(root)),
        "temporary_sources_removed": False,
    }
    paths["logs"].joinpath("build_summary.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    return summary


def cleanup_sources(paths: dict[str, Path], summary: dict) -> None:
    remove_tree(paths["sources"])
    paths["sources"].mkdir(parents=True, exist_ok=True)
    summary["temporary_sources_removed"] = True
    paths["logs"].joinpath("build_summary.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )


def main() -> int:
    root = project_root()
    ensure_not_c_drive(root)
    paths = configure_environment(root)
    print(f"[配置] 项目根目录: {root}")
    print(f"[配置] 临时目录: {paths['base']}")
    summary = build(root, paths)
    cleanup_sources(paths, summary)
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
