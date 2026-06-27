<script setup lang="ts">
import { computed, onMounted, onUnmounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import AppHeader from '@/components/AppHeader.vue'
import Sidebar from '@/components/Sidebar.vue'
import InterviewAnswerBar from '@/components/interview/InterviewAnswerBar.vue'
import type { VoiceRecorderResult } from '@/composables/useVoiceRecorder'
import {
  answerInterviewSessionApi,
  createInterviewSessionApi,
  finishInterviewSessionApi,
  getInterviewReportApi,
  getInterviewReportDownloadUrl,
  getInterviewSessionDetailApi,
  startInterviewSessionApi,
  type InterviewAnswerParams,
  type InterviewReport,
  type InterviewSession,
  type InterviewTurn,
} from '@/api/interview'

const route = useRoute()
const router = useRouter()

const loading = ref(false)
const downloading = ref(false)
const session = ref<InterviewSession | null>(null)
const report = ref<InterviewReport | null>(null)
const selectedHistoryId = ref<number | null>(null)
const answerStartedAt = ref<number | null>(null)

const form = reactive({
  target_position: '前端开发工程师',
  interview_type: 'technical' as 'technical' | 'behavioral' | 'comprehensive',
  difficulty: 'medium' as 'easy' | 'medium' | 'hard',
  question_count: 5,
})

const interviewTypeOptions = [
  { label: '技术面试', value: 'technical' },
  { label: '行为面试', value: 'behavioral' },
  { label: '综合面试', value: 'comprehensive' },
]

const difficultyOptions = [
  { label: '基础', value: 'easy' },
  { label: '进阶', value: 'medium' },
  { label: '深入', value: 'hard' },
]

const dimensionMax: Record<string, number> = {
  岗位相关性: 18,
  技术深度: 24,
  逻辑结构: 18,
  案例与结果: 18,
  表达沟通: 12,
  时间控制: 10,
}

const dimensionMeta: Record<string, { icon: string; className: string }> = {
  岗位相关性: { icon: 'Suitcase', className: 'blue' },
  技术深度: { icon: 'Cpu', className: 'cyan' },
  逻辑结构: { icon: 'Connection', className: 'orange' },
  案例与结果: { icon: 'Star', className: 'purple' },
  表达沟通: { icon: 'ChatDotRound', className: 'green' },
  时间控制: { icon: 'Clock', className: 'red' },
}

const answeredTurns = computed(() => {
  return (session.value?.turns || []).filter((item) => item.answered_at)
})

const activeTurn = computed<InterviewTurn | null>(() => {
  if (session.value?.status === 'finished') return null
  const turns = session.value?.turns || []
  return turns.find((item) => !item.answered_at) || null
})

const isAllAnswered = computed(() => {
  return !!session.value && answeredTurns.value.length >= session.value.question_count
})

const reportReady = computed(() => session.value?.status === 'finished' && !!report.value)
const primaryActionLabel = computed(() => reportReady.value ? '重新开始' : '开始面试')
const primaryActionIcon = computed(() => reportReady.value ? 'RefreshLeft' : 'VideoPlay')
const reportTagText = computed(() => {
  if (!session.value) return ''
  const typeMap: Record<string, string> = {
    technical: '技术面试',
    behavioral: '行为面试',
    comprehensive: '综合面试',
  }
  const difficultyMap: Record<string, string> = {
    easy: '基础',
    medium: '进阶',
    hard: '深入',
  }
  return `${typeMap[session.value.interview_type] || session.value.interview_type} · ${difficultyMap[session.value.difficulty] || session.value.difficulty}`
})

const reportDimensionItems = computed(() => {
  const scores = report.value?.dimension_scores || {}
  return Object.entries(scores).map(([name, value]) => ({
    name,
    value: Number(value),
    max: dimensionMax[name] || 100,
    meta: dimensionMeta[name] || { icon: 'DataLine', className: 'blue' },
  }))
})

const reportHighlights = computed(() => {
  const items = reportDimensionItems.value
  if (!items.length) return { best: '', weak: '', suggestion: report.value?.suggestions?.[0] || '' }
  const sorted = [...items].sort((a, b) => (b.value / b.max) - (a.value / a.max))
  const best = sorted[0]
  const weak = sorted[sorted.length - 1]
  return {
    best: `${best.name}表现相对较好，得分 ${best.value}/${best.max}。`,
    weak: `${weak.name}仍需重点提升，得分 ${weak.value}/${weak.max}。`,
    suggestion: report.value?.suggestions?.[0] || '建议结合逐题反馈，补充更具体的项目细节、技术方案和量化结果。',
  }
})

const reportHeroNotes = computed(() => {
  return [
    {
      title: '优势亮点',
      icon: 'Trophy',
      className: 'good',
      content: report.value?.strengths?.[0] || reportHighlights.value.best || '暂无明显优势表现。',
    },
    {
      title: '待提升项',
      icon: 'Opportunity',
      className: 'warning',
      content: report.value?.weaknesses?.[0] || reportHighlights.value.weak || '需要结合逐题反馈继续提升。',
    },
    {
      title: '总体建议',
      icon: 'Aim',
      className: 'primary',
      content: reportHighlights.value.suggestion,
    },
  ]
})

const reportIntroSummary = computed(() => {
  const summary = report.value?.summary?.trim() || ''
  const firstSentence = summary.match(/^.*?[。！？!?]/)?.[0]
  return firstSentence || summary
})

function dimensionPercent(value: number, max: number) {
  if (!max) return 0
  return Math.max(0, Math.min(100, Math.round((value / max) * 100)))
}

const animatedScore = ref(0)
const scoreRingSize = 220
const scoreRingStroke = 18
const scoreRingCenter = scoreRingSize / 2
const scoreRingRadius = (scoreRingSize - scoreRingStroke) / 2
const scoreRingCircumference = 2 * Math.PI * scoreRingRadius

const scoreRingOffset = computed(() => {
  const percent = Math.max(0, Math.min(100, animatedScore.value)) / 100
  return scoreRingCircumference * (1 - percent)
})

function formatScore(score?: number | null) {
  return Number(score || 0).toFixed(1)
}

let scoreAnimationFrame = 0

function animateScoreTo(targetScore: number) {
  cancelAnimationFrame(scoreAnimationFrame)

  const startScore = animatedScore.value
  const endScore = Math.max(0, Math.min(100, Number(targetScore || 0)))
  const duration = 1100
  const startTime = performance.now()

  function update(currentTime: number) {
    const progress = Math.min((currentTime - startTime) / duration, 1)
    const easeProgress = 1 - Math.pow(1 - progress, 3)
    animatedScore.value = startScore + (endScore - startScore) * easeProgress

    if (progress < 1) {
      scoreAnimationFrame = requestAnimationFrame(update)
    }
  }

  scoreAnimationFrame = requestAnimationFrame(update)
}

function resetAnswerTimer() {
  answerStartedAt.value = Date.now()
}

function resetInterview() {
  session.value = null
  report.value = null
  selectedHistoryId.value = null
  answerStartedAt.value = null
}

function formatStatus(value: string) {
  if (value === 'finished') return '已结束'
  if (value === 'in_progress') return '进行中'
  return '未开始'
}

function scoreStatus(score?: number | null) {
  if (score == null) return 'info'
  if (score >= 85) return 'success'
  if (score >= 70) return 'warning'
  return 'danger'
}

function notifyInterviewHistoryUpdated() {
  window.dispatchEvent(new Event('interview-history-updated'))
}

async function openHistoryById(sessionId: number) {
  if (!Number.isFinite(sessionId) || sessionId <= 0) return
  loading.value = true
  selectedHistoryId.value = sessionId
  try {
    const detail = await getInterviewSessionDetailApi(sessionId)
    session.value = detail.data
    report.value = detail.data.report || null
    if (detail.data.status === 'finished' && !detail.data.report) {
      try {
        const reportRes = await getInterviewReportApi(sessionId)
        report.value = reportRes.data
      } catch {
        report.value = detail.data.report || null
      }
    } else {
      resetAnswerTimer()
    }
  } finally {
    loading.value = false
  }
}

async function createAndStartInterview() {
  if (!form.target_position.trim()) {
    ElMessage.warning('请输入目标岗位')
    return
  }

  loading.value = true
  report.value = null
  try {
    const created = await createInterviewSessionApi({
      title: `${form.target_position} AI面试`,
      target_position: form.target_position.trim(),
      interview_type: form.interview_type,
      difficulty: form.difficulty,
      question_count: form.question_count,
      answer_mode: 'mixed',
    })
    const started = await startInterviewSessionApi(created.data.id)
    session.value = started.data
    selectedHistoryId.value = started.data.id
    resetAnswerTimer()
    await router.replace({
      path: '/interview',
      query: {
        session_id: String(started.data.id),
      },
    })
    notifyInterviewHistoryUpdated()
    ElMessage.success('AI 面试已开始')
  } finally {
    loading.value = false
  }
}

function handlePrimaryInterviewAction() {
  if (reportReady.value) {
    resetInterview()
    router.replace('/interview')
    return
  }
  createAndStartInterview()
}

async function submitAnswerPayload(payload: InterviewAnswerParams, successMessage: string) {
  if (!session.value || !activeTurn.value) return

  const elapsedDuration = answerStartedAt.value
    ? Math.max(1, Math.round((Date.now() - answerStartedAt.value) / 1000))
    : undefined
  const duration = payload.answer_duration_seconds ?? elapsedDuration

  loading.value = true
  try {
    const res = await answerInterviewSessionApi(session.value.id, {
      ...payload,
      answer_duration_seconds: duration,
    })
    session.value = res.data
    resetAnswerTimer()
    notifyInterviewHistoryUpdated()
    ElMessage.success(successMessage)
  } finally {
    loading.value = false
  }
}

async function handleTextAnswer(text: string) {
  await submitAnswerPayload({ answer_text: text }, '文字回答已提交，评分已更新')
}

async function handleVoiceResult(result: VoiceRecorderResult) {
  if (result.extra.transcript_status === 'failed' && !result.extra.transcript) {
    ElMessage.warning('录音已上传，但语音转写失败：未识别到有效语音片段。请检查麦克风输入后重新录制')
    return
  }

  const payload: InterviewAnswerParams = {
    answer_duration_seconds: result.duration,
  }

  if (result.extra.transcript) {
    payload.answer_text = result.extra.transcript
  }
  if (result.extra.audio_url) {
    payload.answer_audio_url = result.extra.audio_url
  }
  if (result.extra.recording_id > 0) {
    payload.recording_id = result.extra.recording_id
  }

  if (!payload.answer_text && !payload.answer_audio_url && !payload.recording_id) {
    ElMessage.warning('本次录音未能成功上传，请重试一次')
    return
  }

  await submitAnswerPayload(payload, '语音回答已提交，评分已更新')
}

function handleVoiceError(message: string) {
  ElMessage.warning(message)
}

async function finishInterview() {
  if (!session.value) return
  loading.value = true
  try {
    const res = await finishInterviewSessionApi(session.value.id)
    report.value = res.data
    session.value = {
      ...session.value,
      status: 'finished',
      total_score: res.data.total_score,
      report: res.data,
    }
    notifyInterviewHistoryUpdated()
    ElMessage.success('面试报告已生成')
  } finally {
    loading.value = false
  }
}

async function downloadReport() {
  if (!session.value) return
  downloading.value = true
  try {
    const token = localStorage.getItem('access_token')
    const response = await fetch(getInterviewReportDownloadUrl(session.value.id), {
      headers: token ? { Authorization: `Bearer ${token}` } : undefined,
    })
    if (!response.ok) {
      ElMessage.error('报告下载失败')
      return
    }
    const blob = await response.blob()
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = url
    link.download = `${session.value.title}-面试报告.docx`
    link.click()
    URL.revokeObjectURL(url)
  } finally {
    downloading.value = false
  }
}

watch(
  () => Number(route.query.session_id) || null,
  (sessionId) => {
    if (sessionId && selectedHistoryId.value !== sessionId) {
      openHistoryById(sessionId)
    } else if (!sessionId) {
      resetInterview()
    }
  },
  { immediate: true },
)

watch(
  () => report.value?.total_score,
  (score) => {
    animateScoreTo(Number(score || 0))
  },
  { immediate: true },
)

onMounted(() => {
  notifyInterviewHistoryUpdated()
  window.addEventListener('interview-create-requested', resetInterview)
})

onUnmounted(() => {
  window.removeEventListener('interview-create-requested', resetInterview)
  cancelAnimationFrame(scoreAnimationFrame)
})
</script>

<template>
  <div class="interview-layout">
    <AppHeader />

    <div class="interview-body">
      <Sidebar />

      <main
        class="interview-main"
        :class="{
          'interview-main-bg': true,
          'interview-main-home': !session && !reportReady,
          'interview-main-session': !!session && !reportReady,
        }"
      >
        <section v-if="!session && !reportReady" class="setup-panel setup-hero-panel">
          <div class="panel-title setup-hero-title">
            <div class="setup-title-left">
              <div>
                <h1>AI 面试室</h1>
                <p>按岗位生成题目，支持文字和语音混合回答，结束后自动生成详细报告。</p>
              </div>
            </div>

            <div class="panel-actions">
              <el-button
                type="primary"
                class="start-interview-btn"
                :loading="loading"
                :icon="primaryActionIcon"
                @click="handlePrimaryInterviewAction"
              >
                {{ primaryActionLabel }}
              </el-button>
            </div>
          </div>

          <el-form :model="form" class="setup-form" label-position="top">
            <el-form-item label="目标岗位">
              <el-input v-model="form.target_position" placeholder="例如：前端开发工程师" />
            </el-form-item>
            <el-form-item label="面试类型">
              <el-segmented v-model="form.interview_type" :options="interviewTypeOptions" />
            </el-form-item>
            <el-form-item label="难度">
              <el-segmented v-model="form.difficulty" :options="difficultyOptions" />
            </el-form-item>
            <el-form-item label="题目数量">
              <el-input-number v-model="form.question_count" :min="1" :max="10" />
            </el-form-item>
          </el-form>
        </section>

        <section v-if="session && !reportReady" class="workspace">
          <div class="question-panel">
            <div class="session-bar">
              <div class="session-bar-main">
                <span class="session-title">{{ session.title }}</span>
                <el-tag :type="session.status === 'finished' ? 'success' : 'primary'">
                  {{ formatStatus(session.status) }}
                </el-tag>
              </div>
              <span class="session-progress">{{ answeredTurns.length }} / {{ session.question_count }}</span>
            </div>

            <div v-if="activeTurn" class="question-box">
              <div class="question-index">第 {{ activeTurn.question_index }} 题</div>
              <p class="question-text">{{ activeTurn.question }}</p>

              <InterviewAnswerBar
                :disabled="loading"
                :loading="loading"
                @send-text="handleTextAnswer"
                @voice-result="handleVoiceResult"
                @voice-error="handleVoiceError"
              />

              <div class="question-actions">
                <el-button
                  :disabled="answeredTurns.length === 0"
                  :loading="loading"
                  :icon="'DocumentChecked'"
                  @click="finishInterview"
                >
                  {{ isAllAnswered ? '结束并生成报告' : '提前结束并生成报告' }}
                </el-button>
              </div>
            </div>

            <div v-else class="finished-box">
              <img class="finished-illustration" src="/面试结束插图.png" alt="面试已结束" />
              <h2>{{ reportReady ? '面试已结束' : '题目已完成' }}</h2>
              <p>
                {{
                  reportReady
                    ? '你已经完成本轮 AI 面试，下面可以查看综合评分和逐题反馈。'
                    : '所有题目已作答完成，点击下方按钮生成最终报告。'
                }}
              </p>
              <div class="question-actions">
                <el-button
                  v-if="session.status !== 'finished'"
                  type="primary"
                  :loading="loading"
                  :icon="'DocumentChecked'"
                  @click="finishInterview"
                >
                  生成面试报告
                </el-button>
              </div>
            </div>
          </div>

          <div class="result-panel">
            <div class="result-panel-header">
              <h2>评分记录</h2>
              <span class="result-panel-tip">每次提交都会在这里追加评分</span>
            </div>

            <div v-if="answeredTurns.length === 0" class="empty-result">
              提交第一题后，这里会显示逐题得分、反馈和改进建议。
            </div>

            <div v-for="turn in answeredTurns" :key="turn.id" class="turn-result">
              <div class="turn-head">
                <span>第 {{ turn.question_index }} 题</span>
                <el-tag :type="scoreStatus(turn.score)">{{ turn.score }}/100</el-tag>
              </div>
              <p class="turn-answer" v-if="turn.answer_text">{{ turn.answer_text }}</p>
              <div class="turn-meta" v-if="turn.answer_duration_seconds || turn.answer_audio_url">
                <span v-if="turn.answer_duration_seconds">回答时长 {{ turn.answer_duration_seconds }} 秒</span>
                <span v-if="turn.answer_audio_url">含语音作答</span>
              </div>
              <p class="feedback">{{ turn.feedback }}</p>
              <p class="suggestion">{{ turn.suggestion }}</p>
            </div>
          </div>
        </section>

        <section v-if="report" class="report-panel report-panel-v2">
          <div class="report-header-v2">
            <div class="report-title-block">
              <div class="report-title-line">
                <h2>面试报告</h2>
                <div class="report-target-pill">
                  <span>目标岗位</span>
                  <strong>{{ session?.target_position || form.target_position }}</strong>
                </div>

                <el-tag v-if="reportTagText" class="report-type-tag">
                  {{ reportTagText }}
                </el-tag>
              </div>

              <p class="report-subtitle">
                {{ reportIntroSummary }}
              </p>
            </div>

            <div class="report-actions">
              <el-button :loading="downloading" :icon="'Download'" @click="downloadReport">
                下载 Word
              </el-button>
              <el-button type="primary" :icon="'RefreshLeft'" @click="handlePrimaryInterviewAction">
                重新开始
              </el-button>
            </div>
          </div>

          <div class="report-main-grid">
            <div class="score-diagnosis-card">
              <div class="score-ring-area">
                <div class="score-ring">
                  <svg
                    class="score-ring-svg"
                    :width="scoreRingSize"
                    :height="scoreRingSize"
                    :viewBox="`0 0 ${scoreRingSize} ${scoreRingSize}`"
                  >
                    <defs>
                      <linearGradient id="scoreRingGradient" x1="0%" y1="0%" x2="100%" y2="100%">
                        <stop offset="0%" stop-color="#5b5cff" />
                        <stop offset="55%" stop-color="#4f7bff" />
                        <stop offset="100%" stop-color="#16c7d8" />
                      </linearGradient>
                    </defs>

                    <circle
                      class="score-ring-track"
                      :cx="scoreRingCenter"
                      :cy="scoreRingCenter"
                      :r="scoreRingRadius"
                      fill="none"
                      :stroke-width="scoreRingStroke"
                    />

                    <circle
                      class="score-ring-progress"
                      :cx="scoreRingCenter"
                      :cy="scoreRingCenter"
                      :r="scoreRingRadius"
                      fill="none"
                      :stroke-width="scoreRingStroke"
                      :stroke-dasharray="scoreRingCircumference"
                      :stroke-dashoffset="scoreRingOffset"
                    />
                  </svg>

                  <div class="score-ring-inner">
                    <span>综合评分</span>
                    <strong>{{ formatScore(animatedScore) }}</strong>
                    <em>/ 100</em>
                  </div>
                </div>
              </div>

              <div class="hero-note-list">
                <div
                  v-for="item in reportHeroNotes"
                  :key="item.title"
                  class="hero-note-item"
                  :class="item.className"
                >
                  <span class="hero-note-icon">
                    <el-icon>
                      <component :is="item.icon" />
                    </el-icon>
                  </span>

                  <div>
                    <h4>{{ item.title }}</h4>
                    <p>{{ item.content }}</p>
                  </div>
                </div>
              </div>
            </div>

            <div class="dimension-board">
              <div class="dimension-board-header">
                <h3>各维度表现</h3>
              </div>

              <div class="dimension-board-grid">
                <div
                  v-for="item in reportDimensionItems"
                  :key="item.name"
                  class="dimension-item"
                  :class="item.meta.className"
                >
                  <div class="dimension-card-head">
                    <span class="dimension-icon">
                      <el-icon>
                        <component :is="item.meta.icon" />
                      </el-icon>
                    </span>

                    <span>{{ item.name }}</span>
                  </div>

                  <div class="dimension-score">
                    {{ item.value }}/{{ item.max }}
                  </div>

                  <el-progress
                    :percentage="dimensionPercent(item.value, item.max)"
                    :stroke-width="7"
                    :show-text="false"
                  />
                </div>
              </div>
            </div>
          </div>

          <div class="diagnosis-panel">
            <div class="diagnosis-column strength-diagnosis">
              <div class="diagnosis-title">
                <span>
                  <el-icon><CircleCheck /></el-icon>
                </span>
                <h3>优势</h3>
              </div>

              <ul>
                <li v-for="item in report.strengths" :key="item">{{ item }}</li>
                <li v-if="!report.strengths?.length">{{ reportHighlights.best }}</li>
              </ul>
            </div>

            <div class="diagnosis-column weakness-diagnosis">
              <div class="diagnosis-title">
                <span>
                  <el-icon><CircleCloseFilled /></el-icon>
                </span>
                <h3>不足</h3>
              </div>

              <ul>
                <li v-for="item in report.weaknesses" :key="item">{{ item }}</li>
                <li v-if="!report.weaknesses?.length">{{ reportHighlights.weak }}</li>
              </ul>
            </div>

          </div>

          <div class="analysis-header">
            <h3>逐题评分详情</h3>
          </div>

          <div class="analysis-list">
            <div
              v-for="item in report.turn_performance"
              :key="item.question_index"
              class="analysis-card analysis-card-v2"
            >
              <div class="analysis-card-top">
                <div>
                  <div class="analysis-question-index">
                    第 {{ item.question_index }} 题（{{ reportTagText || '面试' }}）
                  </div>

                  <p class="analysis-question">
                    {{ item.question }}
                  </p>

                  <p class="time-text">
                    回答时长：{{ item.answer_duration_seconds ?? '未记录' }} 秒
                  </p>
                </div>

                <el-tag :type="scoreStatus(item.score)" class="analysis-score-tag">
                  {{ item.score }}/100
                </el-tag>
              </div>

              <div v-if="item.dimensions" class="mini-dimensions">
                <span v-for="(value, name) in item.dimensions" :key="name">
                  {{ name }} {{ value }}/{{ dimensionMax[name] || 100 }}
                </span>
              </div>

              <details class="analysis-detail">
                <summary>展开详情</summary>

                <div class="evidence-grid">
                  <div>
                    <h4>评分依据</h4>
                    <ul>
                      <li v-for="evidence in item.evidence" :key="evidence">
                        {{ evidence }}
                      </li>
                    </ul>
                  </div>

                  <div>
                    <h4>扣分点</h4>
                    <ul>
                      <li v-for="point in item.missing_points" :key="point">
                        {{ point }}
                      </li>
                    </ul>
                  </div>
                </div>

                <p class="suggestion">{{ item.suggestion }}</p>
              </details>
            </div>
          </div>
        </section>
      </main>
    </div>
  </div>
</template>

<style scoped>
.interview-layout {
  height: 100%;
  min-height: 0;
  display: flex;
  flex-direction: column;
  overflow: hidden;
  background:
    radial-gradient(circle at top, rgba(83, 74, 183, 0.14), transparent 36%),
    var(--color-bg);
}

.interview-body {
  flex: 1;
  min-height: 0;
  display: flex;
  overflow: hidden;
}

.interview-main {
  flex: 1;
  height: 100%;
  min-width: 0;
  min-height: 0;
  overflow-y: auto;
  padding: 24px 24px 40px;
}

.setup-panel,
.question-panel,
.result-panel,
.report-panel {
  background: rgba(255, 255, 255, 0.88);
  border: 1px solid var(--color-border-light);
  border-radius: 24px;
  box-shadow: 0 16px 40px rgba(15, 23, 42, 0.06);
  backdrop-filter: blur(14px);
}

.setup-panel {
  padding: 22px;
  margin-bottom: 16px;
}

.panel-title,
.session-bar,
.turn-head,
.report-title-row,
.dimension-line {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
}

.panel-title h1,
.result-panel h2,
.report-panel h2,
.report-panel h3,
.report-panel h4 {
  margin: 0;
}

.panel-title p,
.score-basis,
.feedback,
.suggestion,
.question-text,
.time-text,
.report-summary p,
.report-panel li,
.turn-answer,
.turn-meta,
.result-panel-tip {
  color: var(--color-text-secondary);
  line-height: 1.65;
}

.panel-actions {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
}

.setup-form {
  margin-top: 18px;
  display: grid;
  grid-template-columns: minmax(220px, 1.5fr) minmax(260px, 1fr) minmax(180px, 0.8fr) 140px;
  gap: 14px;
  align-items: end;
}

.workspace {
  display: grid;
  grid-template-columns: minmax(0, 1.35fr) minmax(320px, 0.95fr);
  gap: 16px;
}

.question-panel,
.result-panel {
  padding: 20px;
}

.session-bar-main {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
}

.session-title {
  font-size: 18px;
  font-weight: 700;
}

.session-progress {
  color: var(--color-text-secondary);
  font-weight: 600;
}

.question-box {
  margin-top: 18px;
  display: grid;
  gap: 18px;
}

.question-index {
  color: var(--color-primary);
  font-weight: 700;
  font-size: 14px;
}

.question-text {
  margin: 0;
  font-size: 17px;
  color: var(--color-text);
}

.question-actions {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
  flex-wrap: wrap;
}

.finished-box,
.empty-result {
  min-height: 240px;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 10px;
  text-align: center;
  color: var(--color-text-secondary);
}

.finished-box {
  min-height: 300px;
  gap: 8px;
  padding: 8px 18px 20px;
}

.finished-illustration {
  width: min(240px, 44%);
  max-width: 260px;
  min-width: 170px;
  height: auto;
  display: block;
  margin: 0 auto 4px;
  object-fit: contain;
  user-select: none;
  pointer-events: none;
  filter: drop-shadow(0 18px 34px rgba(83, 74, 183, 0.08));
}

.finished-box h2 {
  margin: 0;
  color: var(--color-text);
  font-size: 24px;
  line-height: 1.2;
  font-weight: 800;
}

.finished-box p {
  max-width: 520px;
  margin: 0;
  color: var(--color-text-secondary);
  line-height: 1.7;
}

.result-panel {
  display: grid;
  align-content: start;
  gap: 12px;
}

.result-panel-header {
  display: grid;
  gap: 4px;
}

.turn-result {
  padding: 14px 0;
  border-top: 1px solid var(--color-border-light);
}

.turn-result:first-of-type {
  border-top: none;
}

.turn-answer {
  margin: 10px 0 0;
  padding: 12px 14px;
  border-radius: 16px;
  background: rgba(83, 74, 183, 0.06);
  color: var(--color-text);
  white-space: pre-wrap;
  word-break: break-word;
}

.turn-meta {
  display: flex;
  gap: 12px;
  flex-wrap: wrap;
  font-size: 13px;
  margin-top: 8px;
}

.report-panel {
  margin-top: 16px;
  padding: 22px;
  background:
    radial-gradient(circle at 18% 18%, rgba(83, 74, 183, 0.055), transparent 28%),
    rgba(255, 255, 255, 0.92);
}

.report-hero-title {
  align-items: center;
  margin-bottom: 18px;
}

.report-hero-title > div:first-child {
  display: flex;
  align-items: center;
  gap: 12px;
  flex-wrap: wrap;
}

.report-hero-title h2 {
  font-size: 28px;
  line-height: 1.2;
}

.report-type-tag {
  border: none;
  border-radius: 10px;
  background: rgba(83, 74, 183, 0.1);
  color: var(--color-primary);
  font-weight: 700;
}

.report-hero {
  display: grid;
  grid-template-columns: minmax(260px, 340px) minmax(0, 1fr);
  gap: 18px;
  align-items: stretch;
}

.report-score-card,
.report-summary-card {
  min-height: 178px;
  border: 1px solid rgba(83, 74, 183, 0.1);
  border-radius: 20px;
  background: rgba(255, 255, 255, 0.72);
  box-shadow: 0 12px 30px rgba(15, 23, 42, 0.035);
}

.report-score-card {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: center;
  overflow: hidden;
}

.report-score-card::before {
  content: "";
  position: absolute;
  inset: 12px;
  border-radius: 18px;
  background-image: radial-gradient(rgba(83, 74, 183, 0.14) 1.5px, transparent 1.5px);
  background-size: 20px 20px;
  opacity: 0.32;
}

.score-ring {
  position: relative;
  z-index: 1;
  width: 168px;
  height: 168px;
  border-radius: 50%;
  padding: 14px;
  box-shadow:
    0 18px 34px rgba(83, 74, 183, 0.12),
    inset 0 0 0 1px rgba(255, 255, 255, 0.6);
}

.score-ring-inner {
  width: 100%;
  height: 100%;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.92);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  box-shadow: inset 0 0 0 1px rgba(83, 74, 183, 0.08);
}

.score-ring-inner span {
  color: var(--color-text-secondary);
  font-weight: 600;
}

.score-ring-inner strong {
  margin-top: 8px;
  font-size: 46px;
  line-height: 1;
  color: var(--color-primary);
  letter-spacing: 0;
}

.score-ring-inner em {
  margin-top: 6px;
  color: var(--color-text-secondary);
  font-style: normal;
  font-weight: 600;
}

.report-summary-card {
  display: flex;
  align-items: center;
  padding: 24px 28px;
}

.report-summary-card p {
  margin: 0;
  color: var(--color-text);
  font-size: 15px;
  line-height: 1.9;
}

.dimension-grid {
  margin-top: 18px;
  display: grid;
  grid-template-columns: repeat(6, minmax(150px, 1fr));
  gap: 12px;
}

.dimension-item,
.analysis-card {
  border: 1px solid var(--color-border-light);
  border-radius: 20px;
  padding: 14px;
}

.dimension-item {
  background: rgba(255, 255, 255, 0.74);
  border-color: rgba(83, 74, 183, 0.08);
  box-shadow: 0 10px 24px rgba(15, 23, 42, 0.035);
}

.dimension-card-head {
  display: grid;
  grid-template-columns: 36px minmax(0, 1fr) auto;
  align-items: center;
  gap: 10px;
  margin-bottom: 12px;
  font-size: var(--font-sm);
}

.dimension-card-head > span:not(.dimension-icon) {
  color: var(--color-text);
  font-weight: 600;
}

.dimension-card-head strong {
  color: var(--color-text);
  font-size: 16px;
}

.dimension-icon {
  width: 36px;
  height: 36px;
  border-radius: 12px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  color: var(--color-primary);
  background: rgba(83, 74, 183, 0.1);
}

.dimension-item.blue .dimension-icon { color: #2563eb; background: rgba(37, 99, 235, 0.1); }
.dimension-item.cyan .dimension-icon { color: #0891b2; background: rgba(8, 145, 178, 0.1); }
.dimension-item.orange .dimension-icon { color: #f59e0b; background: rgba(245, 158, 11, 0.13); }
.dimension-item.purple .dimension-icon { color: #7c3aed; background: rgba(124, 58, 237, 0.1); }
.dimension-item.green .dimension-icon { color: #10b981; background: rgba(16, 185, 129, 0.1); }
.dimension-item.red .dimension-icon { color: #ef4444; background: rgba(239, 68, 68, 0.1); }

.strength-weakness-grid,
.report-columns,
.evidence-grid {
  margin-top: 18px;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 18px;
}

.insight-card {
  min-height: 150px;
  border-radius: 18px;
  padding: 18px 20px;
  border: 1px solid rgba(83, 74, 183, 0.1);
  background: rgba(255, 255, 255, 0.72);
}

.strength-card {
  border-color: rgba(16, 185, 129, 0.22);
  background: linear-gradient(135deg, rgba(16, 185, 129, 0.09), rgba(255, 255, 255, 0.82));
}

.weakness-card {
  border-color: rgba(239, 68, 68, 0.22);
  background: linear-gradient(135deg, rgba(239, 68, 68, 0.08), rgba(255, 255, 255, 0.82));
}

.insight-title {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-bottom: 10px;
}

.insight-title h3 {
  margin: 0;
  font-size: 18px;
}

.insight-icon {
  width: 38px;
  height: 38px;
  border-radius: 50%;
  display: inline-flex;
  align-items: center;
  justify-content: center;
}

.strength-card .insight-icon {
  color: #10b981;
  background: rgba(16, 185, 129, 0.12);
}

.weakness-card .insight-icon {
  color: #ef4444;
  background: rgba(239, 68, 68, 0.12);
}

.strength-card h3 {
  color: #10b981;
}

.weakness-card h3 {
  color: #ef4444;
}

.insight-card ul {
  margin: 0;
  padding-left: 22px;
  color: var(--color-text);
  line-height: 1.8;
}

.insight-card li::marker {
  color: currentColor;
}

.turn-analysis {
  margin-top: 18px;
}

.turn-analysis > h3 {
  margin: 0 0 12px;
  font-size: 19px;
}

.analysis-card {
  margin-top: 12px;
  background: rgba(255, 255, 255, 0.76);
  box-shadow: 0 10px 24px rgba(15, 23, 42, 0.03);
}

.report-columns > div {
  border: 1px solid rgba(83, 74, 183, 0.08);
  border-radius: 18px;
  padding: 16px 18px;
  background: rgba(255, 255, 255, 0.72);
}

.report-columns h3 {
  margin-bottom: 10px;
  font-size: 17px;
}

.mini-dimensions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin: 10px 0;
}

.mini-dimensions span {
  padding: 4px 9px;
  border-radius: 999px;
  background: rgba(15, 23, 42, 0.05);
  color: var(--color-text-secondary);
  font-size: 12px;
}

@media (max-width: 1200px) {
  .dimension-grid {
    grid-template-columns: repeat(3, minmax(150px, 1fr));
  }
}

@media (max-width: 980px) {
  .interview-body :deep(.sidebar) {
    display: none;
  }

  .interview-main {
    padding: 14px;
  }

  .setup-form,
  .workspace,
  .report-hero,
  .report-columns,
  .strength-weakness-grid,
  .evidence-grid {
    grid-template-columns: 1fr;
  }

  .panel-title,
  .report-title-row,
  .session-bar {
    flex-direction: column;
    align-items: stretch;
  }

  .dimension-grid {
    grid-template-columns: 1fr;
  }

  .report-hero-title {
    align-items: stretch;
  }
}

@media (max-width: 640px) {
  .setup-panel,
  .question-panel,
  .result-panel,
  .report-panel {
    border-radius: 18px;
  }

  .setup-panel,
  .question-panel,
  .result-panel,
  .report-panel,
  .interview-main {
    padding-inline: 12px;
  }

  .report-score-card,
  .report-summary-card {
    min-height: auto;
  }

  .score-ring {
    width: 148px;
    height: 148px;
  }

  .score-ring-inner strong {
    font-size: 38px;
  }

  .question-text {
    font-size: 16px;
  }
}

.report-panel-v2 {
  margin-top: 0;
  padding: 28px 30px 34px;
  border-radius: 28px;
  background:
    radial-gradient(circle at 12% 10%, rgba(83, 74, 183, 0.08), transparent 28%),
    linear-gradient(180deg, rgba(255, 255, 255, 0.96), rgba(255, 255, 255, 0.9));
  border: 1px solid rgba(83, 74, 183, 0.08);
  box-shadow: 0 20px 50px rgba(15, 23, 42, 0.06);
}

.report-header-v2 {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 24px;
  margin-bottom: 26px;
}

.report-title-block {
  min-width: 0;
  flex: 1;
}

.report-title-line {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 10px 12px;
  margin-bottom: 10px;
}

.report-title-line h2 {
  margin: 0;
  font-size: 30px;
  line-height: 1.2;
  font-weight: 800;
  color: #111827;
}

.report-type-tag {
  height: 28px;
  padding: 0 12px;
  border: none;
  border-radius: 10px;
  background: rgba(83, 74, 183, 0.1);
  color: #4f46e5;
  font-weight: 700;
}

.report-target-pill {
  width: fit-content;
  max-width: 100%;
  display: inline-flex;
  align-items: center;
  gap: 10px;
  margin: 0;
  padding: 7px 13px;
  border: 1px solid rgba(79, 70, 229, 0.12);
  border-radius: 12px;
  background:
    linear-gradient(135deg, rgba(79, 70, 229, 0.075), rgba(6, 182, 212, 0.055)),
    rgba(255, 255, 255, 0.76);
  color: #4b5563;
  box-shadow: 0 8px 20px rgba(79, 70, 229, 0.05);
}

.report-target-pill span {
  color: #64748b;
  font-size: 14px;
  font-weight: 600;
}

.report-target-pill strong {
  min-width: 0;
  color: #312e81;
  font-size: 16px;
  font-weight: 800;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.report-subtitle {
  margin: 0;
  max-width: 980px;
  color: #4b5563;
  font-size: 15px;
  line-height: 1.7;
}

.report-actions {
  display: flex;
  gap: 12px;
  flex-shrink: 0;
}

.report-actions :deep(.el-button) {
  height: 42px;
  padding: 0 20px;
  border-radius: 8px;
  font-weight: 600;
}

.report-main-grid {
  display: grid;
  grid-template-columns: minmax(520px, 1.1fr) minmax(430px, 0.9fr);
  gap: 18px;
  margin-bottom: 18px;
}

.score-diagnosis-card,
.dimension-board,
.diagnosis-panel,
.analysis-card-v2 {
  border: 1px solid rgba(83, 74, 183, 0.1);
  border-radius: 20px;
  background: rgba(255, 255, 255, 0.78);
  box-shadow: 0 14px 34px rgba(15, 23, 42, 0.035);
}

.score-diagnosis-card {
  display: grid;
  grid-template-columns: 270px minmax(0, 1fr);
  min-height: 260px;
  overflow: hidden;
}

.score-ring-area {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: center;
  background:
    radial-gradient(rgba(83, 74, 183, 0.16) 1.5px, transparent 1.5px),
    linear-gradient(135deg, rgba(83, 74, 183, 0.04), rgba(6, 182, 212, 0.04));
  background-size: 20px 20px, 100% 100%;
}

.score-ring {
  position: relative;
  width: 220px;
  height: 220px;
  display: flex;
  align-items: center;
  justify-content: center;
}

.score-ring-svg {
  position: absolute;
  inset: 0;
  filter: drop-shadow(0 18px 26px rgba(79, 70, 229, 0.18));
}

.score-ring-track {
  stroke: #edf2ff;
}

.score-ring-progress {
  stroke: url(#scoreRingGradient);
  stroke-linecap: round;
  transform: rotate(-90deg);
  transform-origin: center;
  transition: stroke-dashoffset 0.25s ease-out;
}

.score-ring-inner {
  position: relative;
  z-index: 2;
  width: 154px;
  height: 154px;
  border-radius: 50%;
  background:
    radial-gradient(circle at 35% 25%, rgba(255, 255, 255, 0.95), rgba(255, 255, 255, 0.86)),
    #fff;
  box-shadow:
    inset 0 0 0 1px rgba(79, 70, 229, 0.08),
    0 12px 30px rgba(15, 23, 42, 0.06);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
}

.score-ring-inner span {
  color: #4b5563;
  font-size: 15px;
  font-weight: 700;
}

.score-ring-inner strong {
  margin-top: 10px;
  font-size: 48px;
  line-height: 1;
  font-weight: 850;
  color: #4f46e5;
}

.score-ring-inner em {
  margin-top: 8px;
  color: #6b7280;
  font-style: normal;
  font-size: 16px;
  font-weight: 600;
}

.hero-note-list {
  display: grid;
  align-content: center;
  gap: 14px;
  padding: 20px 24px;
}

.hero-note-item {
  display: grid;
  grid-template-columns: 46px minmax(0, 1fr);
  gap: 14px;
  align-items: flex-start;
}

.hero-note-icon {
  width: 42px;
  height: 42px;
  border-radius: 50%;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  color: #fff;
  box-shadow: 0 10px 22px rgba(83, 74, 183, 0.18);
}

.hero-note-item.good .hero-note-icon {
  background: linear-gradient(135deg, #4f46e5, #60a5fa);
}

.hero-note-item.warning .hero-note-icon {
  background: linear-gradient(135deg, #f59e0b, #fbbf24);
}

.hero-note-item.primary .hero-note-icon {
  background: linear-gradient(135deg, #4f46e5, #06b6d4);
}

.hero-note-item h4 {
  margin: 0 0 6px;
  font-size: 16px;
  font-weight: 800;
  color: #111827;
}

.hero-note-item p {
  margin: 0;
  color: #4b5563;
  font-size: 14px;
  line-height: 1.55;
}

.dimension-board {
  padding: 22px;
}

.dimension-board-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 18px;
}

.dimension-board-header h3 {
  margin: 0;
  font-size: 18px;
  font-weight: 800;
  color: #111827;
}

.dimension-board-header span {
  color: #4f46e5;
  font-size: 13px;
  font-weight: 700;
}

.dimension-board-grid {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 12px;
}

.report-panel-v2 .dimension-item {
  min-height: 100px;
  padding: 16px;
  border-radius: 16px;
  border: 1px solid rgba(83, 74, 183, 0.06);
  background: linear-gradient(180deg, rgba(248, 250, 255, 0.9), rgba(255, 255, 255, 0.96));
  box-shadow: none;
}

.report-panel-v2 .dimension-card-head {
  display: grid;
  grid-template-columns: 36px minmax(0, 1fr);
  gap: 10px;
  align-items: center;
  margin-bottom: 12px;
}

.report-panel-v2 .dimension-card-head > span:not(.dimension-icon) {
  color: #374151;
  font-size: 14px;
  font-weight: 700;
}

.dimension-score {
  margin: 2px 0 10px;
  text-align: right;
  color: #111827;
  font-size: 18px;
  font-weight: 800;
}

.diagnosis-panel {
  position: relative;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  min-height: 148px;
  margin-bottom: 22px;
  overflow: hidden;
}

.diagnosis-column {
  padding: 18px 24px;
}

.strength-diagnosis {
  background: linear-gradient(135deg, rgba(16, 185, 129, 0.08), rgba(255, 255, 255, 0.72));
}

.weakness-diagnosis {
  background: linear-gradient(135deg, rgba(239, 68, 68, 0.06), rgba(255, 255, 255, 0.76));
}

.diagnosis-title {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-bottom: 10px;
}

.diagnosis-title span {
  width: 28px;
  height: 28px;
  border-radius: 50%;
  display: inline-flex;
  align-items: center;
  justify-content: center;
}

.strength-diagnosis .diagnosis-title span {
  color: #16a34a;
  background: rgba(16, 185, 129, 0.14);
}

.weakness-diagnosis .diagnosis-title span {
  color: #ef4444;
  background: rgba(239, 68, 68, 0.14);
}

.diagnosis-title h3 {
  margin: 0;
  font-size: 19px;
  font-weight: 800;
}

.strength-diagnosis h3 {
  color: #10b981;
}

.weakness-diagnosis h3 {
  color: #ef4444;
}

.diagnosis-column ul {
  margin: 0;
  padding-left: 22px;
  color: #4b5563;
  line-height: 1.7;
  font-size: 14px;
}

.diagnosis-column li::marker {
  color: currentColor;
}

.analysis-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  margin-bottom: 14px;
}

.analysis-header h3 {
  margin: 0;
  font-size: 20px;
  font-weight: 800;
  color: #111827;
}

.analysis-list {
  display: grid;
  gap: 14px;
}

.analysis-card-v2 {
  padding: 20px 22px;
  border-radius: 18px;
}

.analysis-card-top {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 18px;
}

.analysis-question-index {
  margin-bottom: 8px;
  color: #111827;
  font-size: 15px;
  font-weight: 700;
}

.analysis-question {
  margin: 0;
  color: #1f2937;
  font-size: 15px;
  line-height: 1.7;
}

.analysis-score-tag {
  flex-shrink: 0;
  font-weight: 700;
}

.analysis-detail {
  margin-top: 10px;
}

.analysis-detail summary {
  cursor: pointer;
  list-style: none;
  width: fit-content;
  margin-left: auto;
  color: #4f46e5;
  font-size: 14px;
  font-weight: 700;
}

.analysis-detail summary::-webkit-details-marker {
  display: none;
}

.analysis-detail summary::after {
  content: "⌄";
  margin-left: 6px;
}

.analysis-detail[open] summary::after {
  content: "⌃";
}

@media (max-width: 1280px) {
  .report-main-grid {
    grid-template-columns: 1fr;
  }

  .dimension-board-grid {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }

  .diagnosis-panel {
    grid-template-columns: 1fr 1fr;
  }
}

@media (max-width: 980px) {
  .report-header-v2,
  .analysis-header,
  .analysis-card-top {
    flex-direction: column;
    align-items: stretch;
  }

  .report-actions {
    width: 100%;
  }

  .report-actions :deep(.el-button) {
    flex: 1;
  }

  .score-diagnosis-card {
    grid-template-columns: 1fr;
  }

  .score-ring-area {
    min-height: 250px;
  }

  .dimension-board-grid,
  .diagnosis-panel {
    grid-template-columns: 1fr;
  }
}

.interview-main {
  position: relative;
  background: transparent;
}

.interview-main-bg {
  padding: 28px 34px 40px;
  overflow-y: auto;
  background-color: #f7f8ff;
  background-image: url('/ai-interview-bg.png');
  background-repeat: no-repeat;
  background-position: center center;
  background-size: cover;
}

.interview-main-home {
  overflow: hidden;
}

.interview-main-session {
  padding: 24px 24px 40px;
}

.interview-main-bg .question-panel,
.interview-main-bg .result-panel {
  background: rgba(255, 255, 255, 0.88);
  border-color: rgba(129, 140, 248, 0.16);
  box-shadow: 0 18px 44px rgba(79, 70, 229, 0.08);
}

.interview-main-bg .report-panel-v2 {
  background:
    radial-gradient(circle at 12% 10%, rgba(83, 74, 183, 0.08), transparent 28%),
    linear-gradient(180deg, rgba(255, 255, 255, 0.94), rgba(255, 255, 255, 0.88));
  border-color: rgba(129, 140, 248, 0.14);
  backdrop-filter: blur(16px);
}

.setup-hero-panel {
  width: min(1320px, calc(100% - 44px));
  margin: 0 auto;
  padding: 34px 40px 36px;
  border-radius: 26px;
  background:
    radial-gradient(circle at 92% 12%, rgba(6, 182, 212, 0.08), transparent 28%),
    linear-gradient(135deg, rgba(255, 255, 255, 0.97), rgba(255, 255, 255, 0.9));
  border: 1px solid rgba(129, 140, 248, 0.14);
  box-shadow:
    0 28px 70px rgba(79, 70, 229, 0.09),
    0 10px 28px rgba(15, 23, 42, 0.04);
  backdrop-filter: blur(18px);
}

.setup-hero-title {
  align-items: flex-start;
  margin-bottom: 34px;
}

.setup-title-left {
  display: flex;
  align-items: flex-start;
}

.setup-title-left h1 {
  margin: 0;
  color: #111827;
  font-size: 32px;
  line-height: 1.15;
  font-weight: 850;
  letter-spacing: 0;
}

.setup-title-left p {
  margin: 10px 0 0;
  color: #64748b;
  font-size: 15px;
  line-height: 1.6;
}

.start-interview-btn {
  width: 154px;
  height: 48px;
  border: none;
  border-radius: 10px;
  font-size: 16px;
  font-weight: 700;
  background: linear-gradient(135deg, #4f46e5 0%, #2563eb 55%, #06b6d4 100%);
  box-shadow: 0 18px 34px rgba(79, 70, 229, 0.28);
}

.setup-hero-panel .setup-form {
  margin-top: 0;
  display: grid;
  grid-template-columns: minmax(260px, 1.25fr) minmax(330px, 1.25fr) minmax(280px, 1fr) 170px;
  gap: 26px;
  align-items: end;
}

.setup-hero-panel :deep(.el-form-item) {
  margin-bottom: 0;
}

.setup-hero-panel :deep(.el-form-item__label) {
  margin-bottom: 9px;
  color: #111827;
  font-size: 15px;
  font-weight: 700;
}

.setup-hero-panel :deep(.el-input__wrapper) {
  height: 48px;
  border-radius: 12px;
  background: rgba(255, 255, 255, 0.78);
  box-shadow: 0 0 0 1px rgba(129, 140, 248, 0.22) inset;
}

.setup-hero-panel :deep(.el-input__inner) {
  color: #111827;
  font-size: 15px;
}

.setup-hero-panel :deep(.el-segmented) {
  width: 100%;
  min-height: 48px;
  height: 48px;
  padding: 5px;
  border-radius: 14px;
  background: rgba(248, 250, 252, 0.92);
  border: 1px solid rgba(148, 163, 184, 0.22);
  box-shadow: inset 0 1px 2px rgba(15, 23, 42, 0.04);
}

.setup-hero-panel :deep(.el-segmented__item) {
  min-width: 0;
  height: 38px;
  padding: 0 16px;
  border-radius: 10px;
  color: #475569;
  font-size: 15px;
  font-weight: 700;
  transition: color 0.2s ease, background 0.2s ease, box-shadow 0.2s ease;
}

.setup-hero-panel :deep(.el-segmented__item-selected) {
  display: none !important;
  opacity: 0 !important;
  background: transparent !important;
  box-shadow: none !important;
}

.setup-hero-panel :deep(.el-segmented__item:hover) {
  color: #4f46e5;
  background: rgba(79, 70, 229, 0.06);
}

.setup-hero-panel :deep(.el-segmented__item.is-selected) {
  color: #4f46e5;
  background: rgba(79, 70, 229, 0.08) !important;
  box-shadow: 0 0 0 1px rgba(79, 70, 229, 0.28) inset;
}

.setup-hero-panel :deep(.el-segmented__item.is-selected .el-segmented__item-label) {
  color: #4f46e5;
}

.setup-hero-panel :deep(.el-input-number) {
  width: 170px;
  height: 48px;
}

.setup-hero-panel :deep(.el-input-number .el-input__wrapper) {
  height: 48px;
  border-radius: 12px;
}

.setup-hero-panel :deep(.el-input-number__decrease),
.setup-hero-panel :deep(.el-input-number__increase) {
  width: 38px;
  border-color: rgba(148, 163, 184, 0.18);
  background: rgba(248, 250, 252, 0.9);
  color: #64748b;
}

.interview-body :deep(.sidebar) {
  background: rgba(255, 255, 255, 0.82);
  border-right: 1px solid rgba(148, 163, 184, 0.16);
  backdrop-filter: blur(16px);
}

@media (max-width: 1200px) {
  .setup-hero-panel {
    width: 100%;
    padding: 30px 28px 34px;
  }

  .setup-hero-panel .setup-form {
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 22px;
  }

  .interview-main-bg {
    background-size: cover, cover, cover;
  }
}

@media (max-width: 760px) {
  .interview-main-home {
    padding: 16px;
  }

  .setup-hero-panel {
    padding: 26px 22px 30px;
    border-radius: 22px;
  }

  .setup-hero-title {
    flex-direction: column;
    margin-bottom: 24px;
  }

  .setup-title-left h1 {
    font-size: 28px;
  }

  .setup-hero-panel .setup-form {
    grid-template-columns: 1fr;
  }

  .start-interview-btn {
    width: 100%;
  }
}
</style>
