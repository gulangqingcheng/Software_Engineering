<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import PageTopHeader from '@/components/PageTopHeader.vue'
import type { DuplicateQuestionGroup, Question } from '@/types'
import {
  createQuestionApi,
  deleteQuestionApi,
  getDuplicateQuestionsApi,
  getQuestionBankApi,
  resolveDuplicateQuestionApi,
  updateQuestionApi,
} from '@/api/question'

const questions = ref<Question[]>([])
const allQuestions = ref<Question[]>([])
const total = ref(0)
const loading = ref(false)
const exporting = ref(false)
const dialogVisible = ref(false)
const duplicateDialogVisible = ref(false)
const editingId = ref<number | null>(null)
const searchKeyword = ref('')
const pagination = reactive({ page: 1, page_size: 20 })
const duplicateGroups = ref<DuplicateQuestionGroup[]>([])
const duplicateSelections = reactive<Record<string, number>>({})

const form = reactive({
  question: '',
  reference_answer: '',
  category: 'general',
  difficulty: 'medium' as 'easy' | 'medium' | 'hard',
  tagsText: '',
})

const categoryOptions = [
  { label: '综合', value: 'general' },
  { label: '前端', value: 'frontend' },
  { label: '后端', value: 'backend' },
  { label: '算法', value: 'algorithm' },
  { label: '系统设计', value: 'system_design' },
  { label: '数据库', value: 'database' },
  { label: '网络', value: 'network' },
  { label: '行为面试', value: 'behavioral' },
  { label: '项目经历', value: 'project' },
]

const sourceMap: Record<string, string> = {
  ai_generated: 'AI生成',
  collected: '录音收录',
  user_uploaded: '手动维护',
  system: '系统题库',
}

const categoryFilter = ref('')
const difficultyFilter = ref('')
const sourceFilter = ref('')
const createdRange = ref<string[]>([])

const sourceOptions = [
  { label: 'AI生成', value: 'ai_generated' },
  { label: '录音收录', value: 'collected' },
  { label: '手动维护', value: 'user_uploaded' },
  { label: '系统题库', value: 'system' },
]

const difficultyMeta: Record<string, { label: string; type: 'success' | 'warning' | 'danger' | 'info'; className: string }> = {
  easy: { label: 'easy', type: 'success', className: 'easy' },
  medium: { label: 'medium', type: 'warning', className: 'medium' },
  hard: { label: 'hard', type: 'danger', className: 'hard' },
}

function getCategoryLabel(value?: string) {
  return categoryOptions.find(item => item.value === value)?.label || value || '未分类'
}

function getDifficultyMeta(value?: string) {
  return difficultyMeta[value || 'medium'] || difficultyMeta.medium
}

function getPrimaryTag(row: Question) {
  const embedded = parseEmbeddedQuestion(row)
  const tags = embedded?.tags || row.tags || []
  if (Array.isArray(tags) && tags.length) return tags[0]
  return getCategoryLabel(row.category)
}

function isInCreatedRange(row: Question) {
  if (!createdRange.value?.length) return true

  const createdTime = new Date(row.created_at || '').getTime()
  if (Number.isNaN(createdTime)) return true

  const start = new Date(`${createdRange.value[0]} 00:00:00`).getTime()
  const end = new Date(`${createdRange.value[1]} 23:59:59`).getTime()

  return createdTime >= start && createdTime <= end
}

const filteredQuestions = computed(() => {
  return questions.value.filter((row) => {
    const matchSource = !sourceFilter.value || row.source === sourceFilter.value
    return matchSource && isInCreatedRange(row)
  })
})

const dashboardStats = computed(() => {
  const statRows = allQuestions.value.length ? allQuestions.value : questions.value
  const aiCount = statRows.filter(item => item.source === 'ai_generated').length
  const collectedCount = statRows.filter(item => item.source === 'collected').length
  const mediumCount = statRows.filter(item => item.difficulty === 'medium').length

  return [
    {
      title: '题目总数',
      value: total.value || statRows.length,
      unit: '道',
      icon: 'Document',
      className: 'primary',
    },
    {
      title: 'AI 生成',
      value: aiCount,
      unit: '道',
      icon: 'Star',
      className: 'purple',
    },
    {
      title: '录音收录',
      value: collectedCount,
      unit: '道',
      icon: 'Microphone',
      className: 'green',
    },
    {
      title: '中等难度',
      value: mediumCount,
      unit: '道',
      icon: 'Clock',
      className: 'orange',
    },
  ]
})

async function fetchAllQuestionsForStats() {
  const pageSize = 100
  const first = await getQuestionBankApi({ page: 1, page_size: pageSize, mine: true })
  const firstPage: any = first.data
  const rows: Question[] = [...(firstPage.items || firstPage.data || [])]
  const allTotal = firstPage.total || rows.length
  const totalPages = Math.ceil(allTotal / pageSize)

  for (let page = 2; page <= totalPages; page += 1) {
    const res = await getQuestionBankApi({ page, page_size: pageSize, mine: true })
    const pageData: any = res.data
    rows.push(...(pageData.items || pageData.data || []))
  }

  allQuestions.value = rows
}

async function fetchQuestions() {
  loading.value = true
  try {
    const res = await getQuestionBankApi({
      ...pagination,
      mine: true,
      keyword: searchKeyword.value || undefined,
      category: categoryFilter.value || undefined,
      difficulty: difficultyFilter.value || undefined,
    })
    const pageData: any = res.data
    questions.value = pageData.items || pageData.data || []
    total.value = pageData.total || 0
    await Promise.all([
      fetchDuplicateGroups(),
      fetchAllQuestionsForStats(),
    ])
  } finally {
    loading.value = false
  }
}

async function fetchDuplicateGroups() {
  const res = await getDuplicateQuestionsApi()
  duplicateGroups.value = res.data || []
}

function resetForm() {
  editingId.value = null
  form.question = ''
  form.reference_answer = ''
  form.category = 'general'
  form.difficulty = 'medium'
  form.tagsText = ''
}

function parseEmbeddedQuestion(row: Question) {
  const candidates = [row.question, row.reference_answer, row.answer]
  for (const value of candidates) {
    const text = String(value || '').trim()
    if (!text || (!text.startsWith('[') && !text.startsWith('{'))) continue
    try {
      const parsed = JSON.parse(text)
      const item = Array.isArray(parsed) ? parsed[0] : parsed
      if (item && typeof item === 'object') return item as Record<string, any>
    } catch {
      // ignore legacy malformed rows
    }
  }
  return null
}

function getQuestionText(row: Question) {
  const embedded = parseEmbeddedQuestion(row)
  return String(embedded?.question || row.question || '')
}

function getAnswerText(row: Question) {
  const embedded = parseEmbeddedQuestion(row)
  return String(embedded?.reference_answer || embedded?.answer || row.reference_answer || row.answer || '')
}

function openCreateDialog() {
  resetForm()
  dialogVisible.value = true
}

function openEditDialog(row: Question) {
  const embedded = parseEmbeddedQuestion(row)
  editingId.value = row.id
  form.question = getQuestionText(row)
  form.reference_answer = getAnswerText(row)
  form.category = embedded?.category || row.category || 'general'
  form.difficulty = embedded?.difficulty || row.difficulty || 'medium'
  const tags = embedded?.tags || row.tags || []
  form.tagsText = Array.isArray(tags) ? tags.join(', ') : String(tags)
  dialogVisible.value = true
}

async function saveQuestion() {
  if (!form.question.trim()) {
    ElMessage.warning('请输入题目')
    return
  }
  const payload = {
    question: form.question.trim(),
    reference_answer: form.reference_answer.trim() || undefined,
    category: form.category,
    difficulty: form.difficulty,
    tags: form.tagsText.split(',').map(tag => tag.trim()).filter(Boolean),
  }
  if (editingId.value) {
    await updateQuestionApi(editingId.value, payload)
    ElMessage.success('题目已更新')
  } else {
    await createQuestionApi(payload as any)
    ElMessage.success('题目已新增')
  }
  dialogVisible.value = false
  fetchQuestions()
}

async function removeQuestion(row: Question) {
  await ElMessageBox.confirm(`确定删除题目“${getQuestionText(row).slice(0, 30)}...”吗？`, '确认删除', { type: 'warning' })
  await deleteQuestionApi(row.id)
  ElMessage.success('题目已删除')
  fetchQuestions()
}

function openDuplicateDialog() {
  duplicateGroups.value.forEach((group) => {
    if (!duplicateSelections[group.question]) duplicateSelections[group.question] = group.items[0]?.id
  })
  duplicateDialogVisible.value = true
}

async function resolveDuplicateGroup(group: DuplicateQuestionGroup) {
  const keepId = duplicateSelections[group.question]
  if (!keepId) {
    ElMessage.warning('请选择要保留的题目记录')
    return
  }
  await resolveDuplicateQuestionApi({ keep_id: keepId, remove_ids: group.items.filter(item => item.id !== keepId).map(item => item.id) })
  ElMessage.success('重复题目已处理')
  await fetchQuestions()
  if (!duplicateGroups.value.length) duplicateDialogVisible.value = false
}

function handleSearch() {
  pagination.page = 1
  fetchQuestions()
}

function handlePageChange(page: number) {
  pagination.page = page
  fetchQuestions()
}

function resetFilters() {
  searchKeyword.value = ''
  categoryFilter.value = ''
  difficultyFilter.value = ''
  sourceFilter.value = ''
  createdRange.value = []
  pagination.page = 1
  fetchQuestions()
}

function handlePageSizeChange(size: number) {
  pagination.page_size = size
  pagination.page = 1
  fetchQuestions()
}

function escapeXml(value: unknown) {
  return String(value ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&apos;')
}

function formatTags(tags?: string[]) {
  return Array.isArray(tags) ? tags.join(', ') : ''
}

const crcTable = (() => {
  const table = new Uint32Array(256)
  for (let i = 0; i < 256; i += 1) {
    let c = i
    for (let k = 0; k < 8; k += 1) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1)
    table[i] = c >>> 0
  }
  return table
})()

function crc32(bytes: Uint8Array) {
  let crc = 0xffffffff
  for (let i = 0; i < bytes.length; i += 1) crc = crcTable[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8)
  return (crc ^ 0xffffffff) >>> 0
}

function writeUint16(target: number[], value: number) { target.push(value & 0xff, (value >>> 8) & 0xff) }
function writeUint32(target: number[], value: number) { target.push(value & 0xff, (value >>> 8) & 0xff, (value >>> 16) & 0xff, (value >>> 24) & 0xff) }

function concatBytes(parts: Uint8Array[]) {
  const result = new Uint8Array(parts.reduce((sum, part) => sum + part.length, 0))
  let offset = 0
  for (const part of parts) { result.set(part, offset); offset += part.length }
  return result
}

function createZip(entries: { name: string; content: string }[]) {
  const encoder = new TextEncoder()
  const parts: Uint8Array[] = []
  const centralParts: Uint8Array[] = []
  let offset = 0
  for (const entry of entries) {
    const nameBytes = encoder.encode(entry.name)
    const contentBytes = encoder.encode(entry.content)
    const crc = crc32(contentBytes)
    const local: number[] = []
    writeUint32(local, 0x04034b50); writeUint16(local, 20); writeUint16(local, 0); writeUint16(local, 0); writeUint16(local, 0); writeUint16(local, 0)
    writeUint32(local, crc); writeUint32(local, contentBytes.length); writeUint32(local, contentBytes.length); writeUint16(local, nameBytes.length); writeUint16(local, 0)
    const localHeader = concatBytes([new Uint8Array(local), nameBytes, contentBytes])
    parts.push(localHeader)
    const central: number[] = []
    writeUint32(central, 0x02014b50); writeUint16(central, 20); writeUint16(central, 20); writeUint16(central, 0); writeUint16(central, 0); writeUint16(central, 0); writeUint16(central, 0)
    writeUint32(central, crc); writeUint32(central, contentBytes.length); writeUint32(central, contentBytes.length); writeUint16(central, nameBytes.length); writeUint16(central, 0); writeUint16(central, 0); writeUint16(central, 0); writeUint16(central, 0); writeUint32(central, 0); writeUint32(central, offset)
    centralParts.push(concatBytes([new Uint8Array(central), nameBytes]))
    offset += localHeader.length
  }
  const centralDirectory = concatBytes(centralParts)
  const end: number[] = []
  writeUint32(end, 0x06054b50); writeUint16(end, 0); writeUint16(end, 0); writeUint16(end, entries.length); writeUint16(end, entries.length); writeUint32(end, centralDirectory.length); writeUint32(end, offset); writeUint16(end, 0)
  return concatBytes([...parts, centralDirectory, new Uint8Array(end)])
}

function cell(value: unknown) {
  return `<c t="inlineStr"><is><t>${escapeXml(value)}</t></is></c>`
}

function buildXlsxBlob(rows: Question[]) {
  const headers = ['序号', '题目', '参考答案', '分类', '难度', '来源', '标签', '创建时间']
  const sheetRows = [
    `<row r="1">${headers.map(cell).join('')}</row>`,
    ...rows.map((item, index) => `<row r="${index + 2}">${[
      index + 1,
      getQuestionText(item),
      getAnswerText(item),
      item.category,
      item.difficulty,
      sourceMap[item.source || ''] || item.source || '未知',
      formatTags(item.tags),
      item.created_at,
    ].map(cell).join('')}</row>`),
  ].join('')
  const sheet = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><cols><col min="1" max="1" width="8" customWidth="1"/><col min="2" max="2" width="60" customWidth="1"/><col min="3" max="3" width="80" customWidth="1"/><col min="4" max="8" width="18" customWidth="1"/></cols><sheetData>${sheetRows}</sheetData></worksheet>`
  const files = [
    { name: '[Content_Types].xml', content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>` },
    { name: '_rels/.rels', content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>` },
    { name: 'xl/workbook.xml', content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="我的题库" sheetId="1" r:id="rId1"/></sheets></workbook>` },
    { name: 'xl/_rels/workbook.xml.rels', content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>` },
    { name: 'xl/styles.xml', content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts><fills count="1"><fill><patternFill patternType="none"/></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs></styleSheet>` },
    { name: 'xl/worksheets/sheet1.xml', content: sheet },
  ]
  return new Blob([createZip(files)], { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' })
}

async function exportQuestions() {
  exporting.value = true
  try {
    const pageSize = 100
    const first = await getQuestionBankApi({ page: 1, page_size: pageSize, mine: true, keyword: searchKeyword.value || undefined })
    const firstPage: any = first.data
    const exportRows: Question[] = [...(firstPage.items || firstPage.data || [])]
    const exportTotal = firstPage.total || exportRows.length
    const totalPages = Math.ceil(exportTotal / pageSize)
    for (let page = 2; page <= totalPages; page += 1) {
      const res = await getQuestionBankApi({ page, page_size: pageSize, mine: true, keyword: searchKeyword.value || undefined })
      const pageData: any = res.data
      exportRows.push(...(pageData.items || pageData.data || []))
    }
    if (!exportRows.length) {
      ElMessage.warning('暂无可导出的题目')
      return
    }
    const url = URL.createObjectURL(buildXlsxBlob(exportRows))
    const link = document.createElement('a')
    link.href = url
    link.download = `我的题库_${new Date().toISOString().slice(0, 10)}.xlsx`
    link.click()
    URL.revokeObjectURL(url)
    ElMessage.success('题库已导出')
  } finally {
    exporting.value = false
  }
}

onMounted(fetchQuestions)
</script>

<template>
  <div class="my-question-page">
    <PageTopHeader title="我的题库" show-profile-entry />
    <main class="my-question-content">
      <div class="question-hero">
        <div>
          <h2>我的题库</h2>
          <p>查看和管理您在对话中积累的题目，沉淀学生或应聘者的个性化面试重点。</p>

          <el-button
            v-if="duplicateGroups.length"
            class="duplicate-alert"
            type="warning"
            link
            :icon="'WarningFilled'"
            @click="openDuplicateDialog"
          >
            存在重复题目！
          </el-button>
        </div>

        <div class="hero-actions">
          <el-button :icon="'Download'" :loading="exporting" @click="exportQuestions">
            导出 Excel
          </el-button>

          <el-button type="primary" :icon="'Plus'" @click="openCreateDialog">
            新增题目
          </el-button>
        </div>
      </div>

      <div class="stats-grid">
        <div
          v-for="item in dashboardStats"
          :key="item.title"
          class="stat-card"
          :class="item.className"
        >
          <div class="stat-icon">
            <el-icon>
              <component :is="item.icon" />
            </el-icon>
          </div>

          <div class="stat-info">
            <span>{{ item.title }}</span>
            <strong>{{ item.value }}<em>{{ item.unit }}</em></strong>
          </div>
        </div>
      </div>

      <div class="filter-card">
        <div class="search-group">
          <el-input
            v-model="searchKeyword"
            placeholder="输入题目或答案关键词搜索..."
            clearable
            :prefix-icon="'Search'"
            @keyup.enter="handleSearch"
            @clear="handleSearch"
          />

          <el-button type="primary" @click="handleSearch">
            搜索
          </el-button>
        </div>

        <el-select
          v-model="categoryFilter"
          class="filter-select"
          clearable
          placeholder="全部分类"
          @change="handleSearch"
          @clear="handleSearch"
        >
          <el-option
            v-for="opt in categoryOptions"
            :key="opt.value"
            :label="opt.label"
            :value="opt.value"
          />
        </el-select>

        <el-select
          v-model="difficultyFilter"
          class="filter-select"
          clearable
          placeholder="全部难度"
          @change="handleSearch"
          @clear="handleSearch"
        >
          <el-option label="easy" value="easy" />
          <el-option label="medium" value="medium" />
          <el-option label="hard" value="hard" />
        </el-select>

        <el-select
          v-model="sourceFilter"
          class="filter-select"
          clearable
          placeholder="全部来源"
        >
          <el-option
            v-for="opt in sourceOptions"
            :key="opt.value"
            :label="opt.label"
            :value="opt.value"
          />
        </el-select>

        <el-date-picker
          v-model="createdRange"
          class="date-filter"
          type="daterange"
          value-format="YYYY-MM-DD"
          start-placeholder="开始日期"
          end-placeholder="结束日期"
          range-separator="→"
        />

        <el-button :icon="'RefreshRight'" @click="resetFilters">
          重置
        </el-button>
      </div>

      <div class="table-card">
        <el-table
          :data="filteredQuestions"
          v-loading="loading"
          class="question-table"
        >
          <el-table-column label="题目" min-width="420" show-overflow-tooltip>
            <template #default="{ row }">
              <div class="question-cell">
                <div class="question-main">
                  <p>{{ getQuestionText(row) }}</p>

                  <div class="question-tags">
                    <el-tag size="small" effect="plain">
                      {{ getPrimaryTag(row) }}
                    </el-tag>

                    <el-tag size="small" type="info" effect="plain">
                      {{ getCategoryLabel(row.category) }}
                    </el-tag>
                  </div>
                </div>
              </div>
            </template>
          </el-table-column>

          <el-table-column label="答案" min-width="360" show-overflow-tooltip>
            <template #default="{ row }">
              <span class="answer-text">
                {{ getAnswerText(row) || '未填写' }}
              </span>
            </template>
          </el-table-column>

          <el-table-column label="分类" width="120">
            <template #default="{ row }">
              <span class="plain-text">{{ row.category || 'general' }}</span>
            </template>
          </el-table-column>

          <el-table-column label="难度" width="120">
            <template #default="{ row }">
              <el-tag
                class="difficulty-tag"
                :class="getDifficultyMeta(row.difficulty).className"
                :type="getDifficultyMeta(row.difficulty).type"
                size="small"
                effect="plain"
              >
                {{ getDifficultyMeta(row.difficulty).label }}
              </el-tag>
            </template>
          </el-table-column>

          <el-table-column label="来源" width="130">
            <template #default="{ row }">
              <span class="plain-text">
                {{ sourceMap[row.source || ''] || row.source || '未知' }}
              </span>
            </template>
          </el-table-column>

          <el-table-column prop="created_at" label="创建时间" width="180" />

          <el-table-column label="操作" width="150" fixed="right">
            <template #default="{ row }">
              <div class="action-buttons">
                <el-button link type="primary" size="small" @click="openEditDialog(row)">
                  编辑
                </el-button>

                <el-button link type="danger" size="small" @click="removeQuestion(row)">
                  删除
                </el-button>
              </div>
            </template>
          </el-table-column>
        </el-table>

        <div class="table-footer">
          <span>共 {{ total }} 条</span>

          <el-pagination
            v-model:current-page="pagination.page"
            v-model:page-size="pagination.page_size"
            :page-sizes="[10, 20, 50, 100]"
            :total="total"
            layout="prev, pager, next, sizes"
            background
            @current-change="handlePageChange"
            @size-change="handlePageSizeChange"
          />
        </div>
      </div>

      <el-dialog v-model="dialogVisible" :title="editingId ? '编辑题目' : '新增题目'" width="640px">
        <el-form label-width="90px">
          <el-form-item label="题目" required><el-input v-model="form.question" type="textarea" :rows="3" /></el-form-item>
          <el-form-item label="参考答案"><el-input v-model="form.reference_answer" type="textarea" :rows="6" /></el-form-item>
          <el-form-item label="分类"><el-select v-model="form.category" style="width: 100%"><el-option v-for="opt in categoryOptions" :key="opt.value" :label="opt.label" :value="opt.value" /></el-select></el-form-item>
          <el-form-item label="难度"><el-radio-group v-model="form.difficulty"><el-radio-button label="easy">简单</el-radio-button><el-radio-button label="medium">中等</el-radio-button><el-radio-button label="hard">困难</el-radio-button></el-radio-group></el-form-item>
          <el-form-item label="标签"><el-input v-model="form.tagsText" placeholder="多个标签用英文逗号分隔" /></el-form-item>
        </el-form>
        <template #footer><el-button @click="dialogVisible = false">取消</el-button><el-button type="primary" @click="saveQuestion">保存</el-button></template>
      </el-dialog>

      <el-dialog v-model="duplicateDialogVisible" title="处理重复题目" width="760px">
        <div v-if="duplicateGroups.length" class="duplicate-list">
          <section v-for="group in duplicateGroups" :key="group.question" class="duplicate-group">
            <h3>{{ group.question }}</h3>
            <el-radio-group v-model="duplicateSelections[group.question]" class="duplicate-options">
              <el-radio v-for="item in group.items" :key="item.id" :label="item.id" border><div class="duplicate-option"><strong>保留记录 #{{ item.id }}</strong><span>{{ getAnswerText(item) || '未填写答案' }}</span><small>{{ sourceMap[item.source || ''] || item.source || '未知' }} · {{ item.created_at }}</small></div></el-radio>
            </el-radio-group>
            <div class="duplicate-actions"><el-button type="primary" size="small" @click="resolveDuplicateGroup(group)">保留所选，删除其他</el-button></div>
          </section>
        </div>
        <el-empty v-else description="暂无重复题目" />
      </el-dialog>
    </main>
  </div>
</template>

<style scoped>
.my-question-page {
  height: 100%;
  display: flex;
  flex-direction: column;
  overflow: hidden;
  background:
    radial-gradient(circle at 12% 8%, rgba(79, 70, 229, 0.08), transparent 28%),
    linear-gradient(180deg, #f8fbff 0%, #f6f8fc 100%);
}

.my-question-content {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  overflow-x: hidden;
  padding: 34px 46px 42px;
}

.question-hero {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 24px;
  margin-bottom: 26px;
}

.question-hero h2 {
  margin: 0;
  color: #111827;
  font-size: 30px;
  line-height: 1.2;
  font-weight: 850;
  letter-spacing: 0;
}

.question-hero p {
  margin: 10px 0 0;
  color: #64748b;
  font-size: 15px;
}

.hero-actions {
  display: flex;
  gap: 14px;
  flex-shrink: 0;
}

.hero-actions :deep(.el-button) {
  height: 42px;
  padding: 0 20px;
  border-radius: 8px;
  font-weight: 700;
}

.hero-actions :deep(.el-button--primary) {
  border: none;
  background: linear-gradient(135deg, #4f46e5, #06b6d4);
  box-shadow: 0 14px 26px rgba(79, 70, 229, 0.22);
}

.duplicate-alert {
  margin-top: 10px;
  font-weight: 700;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 18px;
  margin-bottom: 18px;
}

.stat-card {
  min-height: 104px;
  display: flex;
  align-items: center;
  gap: 18px;
  padding: 22px 24px;
  border-radius: 20px;
  background: rgba(255, 255, 255, 0.86);
  border: 1px solid rgba(148, 163, 184, 0.18);
  box-shadow: 0 18px 40px rgba(15, 23, 42, 0.045);
}

.stat-icon {
  width: 58px;
  height: 58px;
  border-radius: 20px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-size: 28px;
  flex-shrink: 0;
}

.stat-card.primary .stat-icon {
  color: #4f46e5;
  background: linear-gradient(135deg, rgba(79, 70, 229, 0.18), rgba(96, 165, 250, 0.12));
}

.stat-card.purple .stat-icon {
  color: #7c3aed;
  background: linear-gradient(135deg, rgba(124, 58, 237, 0.16), rgba(167, 139, 250, 0.12));
}

.stat-card.green .stat-icon {
  color: #10b981;
  background: linear-gradient(135deg, rgba(16, 185, 129, 0.16), rgba(52, 211, 153, 0.12));
}

.stat-card.orange .stat-icon {
  color: #f59e0b;
  background: linear-gradient(135deg, rgba(245, 158, 11, 0.18), rgba(251, 191, 36, 0.12));
}

.stat-info {
  min-width: 0;
}

.stat-info span {
  color: #64748b;
  font-size: 14px;
  font-weight: 600;
}

.stat-info strong {
  display: block;
  margin-top: 6px;
  color: #111827;
  font-size: 28px;
  line-height: 1;
  font-weight: 850;
}

.stat-info em {
  margin-left: 4px;
  color: #475569;
  font-size: 14px;
  font-style: normal;
  font-weight: 700;
}

.filter-card {
  display: grid;
  grid-template-columns: minmax(320px, 1.6fr) 160px 160px 160px 320px auto;
  gap: 14px;
  align-items: end;
  padding: 18px;
  margin-bottom: 0;
  border-radius: 20px 20px 0 0;
  background: rgba(255, 255, 255, 0.9);
  border: 1px solid rgba(148, 163, 184, 0.18);
  border-bottom: none;
  box-shadow: 0 18px 40px rgba(15, 23, 42, 0.045);
}

.search-group {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 76px;
  gap: 10px;
}

.filter-card :deep(.el-input__wrapper),
.filter-card :deep(.el-select__wrapper),
.filter-card :deep(.el-date-editor) {
  min-height: 40px;
  border-radius: 10px;
  box-shadow: 0 0 0 1px rgba(148, 163, 184, 0.18) inset;
}

.filter-card :deep(.el-button) {
  height: 40px;
  border-radius: 10px;
  font-weight: 700;
}

.filter-card :deep(.el-button--primary) {
  border: none;
  background: linear-gradient(135deg, #4f46e5, #2563eb);
}

.table-card {
  overflow: hidden;
  border-radius: 0 0 20px 20px;
  background: rgba(255, 255, 255, 0.94);
  border: 1px solid rgba(148, 163, 184, 0.18);
  box-shadow: 0 18px 40px rgba(15, 23, 42, 0.045);
}

.question-table {
  width: 100%;
}

.question-table :deep(.el-table__header-wrapper th) {
  height: 52px;
  background: #f8fafc;
  color: #64748b;
  font-size: 14px;
  font-weight: 800;
}

.question-table :deep(.el-table__row) {
  height: 62px;
}

.question-table :deep(.el-table__cell) {
  border-bottom: 1px solid #eef2f7;
}

.question-cell {
  display: flex;
  align-items: center;
  min-width: 0;
}

.question-main {
  min-width: 0;
}

.question-main p {
  margin: 0;
  color: #334155;
  font-size: 14px;
  font-weight: 600;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.question-tags {
  display: flex;
  gap: 6px;
  margin-top: 6px;
  min-width: 0;
}

.answer-text,
.plain-text {
  color: #64748b;
  font-size: 14px;
}

.difficulty-tag {
  min-width: 58px;
  justify-content: center;
  border-radius: 7px;
  font-weight: 700;
}

.difficulty-tag.easy {
  color: #10b981;
  background: rgba(16, 185, 129, 0.08);
  border-color: rgba(16, 185, 129, 0.24);
}

.difficulty-tag.medium {
  color: #f59e0b;
  background: rgba(245, 158, 11, 0.08);
  border-color: rgba(245, 158, 11, 0.24);
}

.difficulty-tag.hard {
  color: #ef4444;
  background: rgba(239, 68, 68, 0.08);
  border-color: rgba(239, 68, 68, 0.24);
}

.action-buttons {
  display: flex;
  gap: 8px;
}

.table-footer {
  min-height: 66px;
  padding: 14px 20px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  color: #64748b;
  border-top: 1px solid #eef2f7;
}

.table-footer :deep(.el-pagination.is-background .el-pager li) {
  border-radius: 8px;
  background: #fff;
  border: 1px solid #e5e7eb;
}

.table-footer :deep(.el-pagination.is-background .el-pager li.is-active) {
  color: #fff;
  background: #4f46e5;
  border-color: #4f46e5;
}

.duplicate-list {
  display: flex;
  flex-direction: column;
  gap: var(--spacing-md);
  max-height: 60vh;
  overflow: auto;
}

.duplicate-group {
  padding: var(--spacing-md);
  border: 1px solid var(--color-border-light);
  border-radius: var(--radius-md);
}

.duplicate-group h3 {
  margin: 0 0 var(--spacing-sm);
  font-size: var(--font-md);
  color: var(--color-text);
  line-height: 1.5;
}

.duplicate-options {
  display: flex;
  flex-direction: column;
  align-items: stretch;
  gap: var(--spacing-sm);
  width: 100%;
}

.duplicate-options :deep(.el-radio) {
  height: auto;
  margin-right: 0;
  padding: var(--spacing-sm);
}

.duplicate-options :deep(.el-radio__label) {
  white-space: normal;
  width: 100%;
}

.duplicate-option {
  display: flex;
  flex-direction: column;
  gap: 4px;
  line-height: 1.5;
}

.duplicate-option span {
  color: var(--color-text);
}

.duplicate-option small {
  color: var(--color-text-secondary);
}

.duplicate-actions {
  display: flex;
  justify-content: flex-end;
  margin-top: var(--spacing-sm);
}

@media (max-width: 1400px) {
  .stats-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }

  .filter-card {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }

  .search-group {
    grid-column: span 3;
  }

  .date-filter {
    width: 100%;
  }
}

@media (max-width: 900px) {
  .my-question-content {
    padding: 22px 18px;
  }

  .question-hero {
    flex-direction: column;
  }

  .hero-actions {
    width: 100%;
  }

  .hero-actions :deep(.el-button) {
    flex: 1;
  }

  .stats-grid,
  .filter-card {
    grid-template-columns: 1fr;
  }

  .search-group {
    grid-column: span 1;
  }

  .table-footer {
    flex-direction: column;
    align-items: stretch;
    gap: 12px;
  }
}
</style>
