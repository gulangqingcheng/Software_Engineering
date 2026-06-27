<script setup lang="ts">
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { ElMessage } from 'element-plus'
import PageTopHeader from '@/components/PageTopHeader.vue'
import { useAuthStore } from '@/stores/auth'
import type { UserInfo } from '@/types'
import {
  getProfileApi,
  updateProfileApi,
  changePasswordApi,
  changeUsernameApi,
  uploadAvatarApi,
  toggleAiUseApi,
} from '@/api/profile'

type TabKey = 'account' | 'profile' | 'security'

const authStore = useAuthStore()
const activeTab = ref<TabKey>('account')
const userInfo = ref<UserInfo | null>(null)
const profileSaving = ref(false)
const avatarUploading = ref(false)
const avatarInputRef = ref<HTMLInputElement | null>(null)
const avatarTimestamp = ref(Date.now())
const usernameDialogVisible = ref(false)
const newUsername = ref('')
const usernameSubmitting = ref(false)
const passwordDialogVisible = ref(false)
const passwordSubmitting = ref(false)
const aiToggling = ref(false)

const navItems = [
  { key: 'account' as const, label: '账号信息', icon: 'User' },
  { key: 'profile' as const, label: '个人信息', icon: 'EditPen' },
  { key: 'security' as const, label: '账号安全', icon: 'Lock' },
]

const profileForm = reactive({
  age: null as number | null,
  gender: '',
  major: '',
  grade: '',
  university: '',
  education_level: '',
  degree: '',
  graduation_year: '',
  target_position: '',
  target_city: '',
  skills: '',
  certificates: '',
  internship_experience: '',
})

const passwordForm = reactive({ old_password: '', new_password: '', confirm_password: '' })

watch(() => authStore.user?.avatar_url, () => { avatarTimestamp.value = Date.now() })

const avatarUrl = computed(() => {
  const url = userInfo.value?.avatar_url || authStore.currentUser?.avatar_url || ''
  if (!url) return ''
  return url.includes('?') ? `${url}&t=${avatarTimestamp.value}` : `${url}?t=${avatarTimestamp.value}`
})

const aiSwitchValue = computed({
  get: () => userInfo.value?.profile?.allow_ai_use ?? true,
  set: (val: boolean) => handleToggleAi(val),
})

async function loadUserInfo() {
  try {
    const res = await getProfileApi()
    userInfo.value = res.data
    const p = res.data.profile
    if (p) {
      profileForm.age = p.age ?? null
      profileForm.gender = p.gender ?? ''
      profileForm.major = p.major ?? ''
      profileForm.grade = p.grade ?? ''
      profileForm.university = p.university ?? ''
      profileForm.education_level = p.education_level ?? ''
      profileForm.degree = p.degree ?? ''
      profileForm.graduation_year = p.graduation_year ?? ''
      profileForm.target_position = p.target_position ?? ''
      profileForm.target_city = p.target_city ?? ''
      profileForm.skills = p.skills ?? ''
      profileForm.certificates = p.certificates ?? ''
      profileForm.internship_experience = p.internship_experience ?? ''
    }
  } catch {
    ElMessage.error('加载个人信息失败')
  }
}

async function handleSaveProfile() {
  profileSaving.value = true
  try {
    await updateProfileApi({ ...profileForm, age: profileForm.age ?? undefined })
    ElMessage.success('个人资料保存成功')
    await loadUserInfo()
  } catch {
    ElMessage.error('保存失败，请重试')
  } finally {
    profileSaving.value = false
  }
}

function handleAvatarClick() {
  avatarInputRef.value?.click()
}

async function handleAvatarChange(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  if (!['image/jpeg', 'image/png', 'image/gif', 'image/webp'].includes(file.type)) {
    ElMessage.error('仅支持 JPG、PNG、GIF、WebP 格式的头像')
    input.value = ''
    return
  }
  if (file.size > 5 * 1024 * 1024) {
    ElMessage.error('头像文件不能超过 5MB')
    input.value = ''
    return
  }
  avatarUploading.value = true
  try {
    const res = await uploadAvatarApi(file)
    if (authStore.user) {
      authStore.user.avatar_url = res.data.avatar_url
      localStorage.setItem('user', JSON.stringify(authStore.user))
    }
    if (userInfo.value) userInfo.value.avatar_url = res.data.avatar_url
    avatarTimestamp.value = Date.now()
    ElMessage.success('头像上传成功')
  } catch {
    ElMessage.error('头像上传失败')
  } finally {
    avatarUploading.value = false
    input.value = ''
  }
}

function openUsernameDialog() {
  newUsername.value = userInfo.value?.username || authStore.currentUser?.username || ''
  usernameDialogVisible.value = true
}

async function handleChangeUsername() {
  const username = newUsername.value.trim()
  if (!username) {
    ElMessage.warning('用户名不能为空')
    return
  }
  usernameSubmitting.value = true
  try {
    const res = await changeUsernameApi({ new_username: username })
    authStore.user = res.data as any
    localStorage.setItem('user', JSON.stringify(res.data))
    userInfo.value = res.data
    ElMessage.success('用户名修改成功')
    usernameDialogVisible.value = false
  } catch {
    ElMessage.error('用户名修改失败')
  } finally {
    usernameSubmitting.value = false
  }
}

function openPasswordDialog() {
  passwordForm.old_password = ''
  passwordForm.new_password = ''
  passwordForm.confirm_password = ''
  passwordDialogVisible.value = true
}

async function handleChangePassword() {
  if (!passwordForm.old_password) {
    ElMessage.warning('请输入旧密码')
    return
  }
  if (passwordForm.new_password.length < 6) {
    ElMessage.warning('新密码长度不能少于 6 位')
    return
  }
  if (passwordForm.new_password !== passwordForm.confirm_password) {
    ElMessage.warning('两次输入的新密码不一致')
    return
  }
  passwordSubmitting.value = true
  try {
    await changePasswordApi({ old_password: passwordForm.old_password, new_password: passwordForm.new_password })
    ElMessage.success('密码修改成功，请重新登录')
    passwordDialogVisible.value = false
    setTimeout(() => authStore.logout(), 1200)
  } catch {
    ElMessage.error('密码修改失败，请检查旧密码是否正确')
  } finally {
    passwordSubmitting.value = false
  }
}

async function handleToggleAi(val: boolean) {
  aiToggling.value = true
  try {
    await toggleAiUseApi({ allow_ai_use: val })
    if (userInfo.value?.profile) userInfo.value.profile.allow_ai_use = val
    ElMessage.success(val ? '已开启 AI 个性化' : '已关闭 AI 个性化')
  } catch {
    ElMessage.error('设置失败')
  } finally {
    aiToggling.value = false
  }
}

onMounted(loadUserInfo)
</script>

<template>
  <div class="profile-page">
    <PageTopHeader title="个人中心" show-questions-entry />
    <div class="profile-body">
      <aside class="profile-nav">
        <div v-for="item in navItems" :key="item.key" class="nav-item" :class="{ active: activeTab === item.key }" @click="activeTab = item.key">
          <el-icon :size="18"><component :is="item.icon" /></el-icon>
          <span>{{ item.label }}</span>
        </div>
      </aside>

      <main class="profile-content">
        <div v-if="activeTab === 'account'" class="tab-content">
          <h2 class="content-title">账号信息</h2>
          <el-card class="info-card" shadow="never">
            <div class="avatar-section">
              <div class="avatar-wrapper" @click="handleAvatarClick">
                <el-avatar :size="80" :src="avatarUrl" :style="{ backgroundColor: '#534AB7' }">{{ authStore.currentUser?.username?.charAt(0)?.toUpperCase() || 'U' }}</el-avatar>
                <div class="avatar-overlay" :class="{ uploading: avatarUploading }">
                  <el-icon :size="20" v-if="!avatarUploading"><Camera /></el-icon>
                  <el-icon :size="20" class="is-loading" v-else><Loading /></el-icon>
                </div>
              </div>
              <span class="avatar-hint">点击更换头像（JPG/PNG/GIF/WebP，5MB 内）</span>
            </div>
          </el-card>
          <el-card class="info-card" shadow="never">
            <div class="info-list">
              <div class="info-item"><span class="info-label">用户名</span><span class="info-value">{{ userInfo?.username }}</span><el-button size="small" text type="primary" @click="openUsernameDialog">修改</el-button></div>
              <div class="info-item"><span class="info-label">邮箱</span><span class="info-value">{{ userInfo?.email || '未设置' }}</span></div>
              <div class="info-item"><span class="info-label">角色</span><el-tag size="small" :type="authStore.isAdmin ? 'danger' : 'info'">{{ authStore.isAdmin ? '管理员' : '普通用户' }}</el-tag></div>
              <div class="info-item"><span class="info-label">注册时间</span><span class="info-value">{{ userInfo?.created_at ? new Date(userInfo.created_at).toLocaleDateString('zh-CN') : '-' }}</span></div>
            </div>
          </el-card>
        </div>

        <div v-if="activeTab === 'profile'" class="tab-content">
          <h2 class="content-title">个人信息</h2>
          <el-card class="info-card" shadow="never">
            <div class="info-item ai-item">
              <div class="ai-info">
                <span class="info-label strong">允许 AI 使用我的个人信息</span>
                <span class="ai-desc">开启后，AI 会结合学历、专业、目标岗位、技能和经历给出更个性化的建议。</span>
              </div>
              <el-switch v-model="aiSwitchValue" :loading="aiToggling" active-color="#534AB7" size="large" />
            </div>
          </el-card>

          <h2 class="content-title small-title">求职信息</h2>
          <el-card class="info-card" shadow="never">
            <el-form :model="profileForm" label-width="82px" label-position="left" class="profile-form">
              <el-row :gutter="20">
                <el-col :span="12"><el-form-item label="年龄"><el-input-number v-model="profileForm.age" :min="1" :max="120" placeholder="请输入年龄" controls-position="right" style="width: 100%" /></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="性别"><el-select v-model="profileForm.gender" placeholder="请选择性别" clearable style="width: 100%"><el-option label="男" value="male" /><el-option label="女" value="female" /><el-option label="其他" value="other" /></el-select></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="学校"><el-input v-model="profileForm.university" placeholder="请输入学校名称" /></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="年级"><el-input v-model="profileForm.grade" placeholder="如：大四、研二" /></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="学历"><el-select v-model="profileForm.education_level" placeholder="请选择学历" clearable style="width: 100%"><el-option label="专科" value="专科" /><el-option label="本科" value="本科" /><el-option label="硕士" value="硕士" /><el-option label="博士" value="博士" /><el-option label="其他" value="其他" /></el-select></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="学位"><el-input v-model="profileForm.degree" placeholder="如：工学学士" /></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="毕业年份"><el-input v-model="profileForm.graduation_year" placeholder="如：2026" /></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="专业"><el-input v-model="profileForm.major" placeholder="请输入专业名称" /></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="目标岗位"><el-input v-model="profileForm.target_position" placeholder="如：中药研发、Java 后端" /></el-form-item></el-col>
                <el-col :span="12"><el-form-item label="目标城市"><el-input v-model="profileForm.target_city" placeholder="如：杭州、上海" /></el-form-item></el-col>
              </el-row>
              <el-form-item label="技能"><el-input v-model="profileForm.skills" placeholder="用逗号分隔，如 Python、数据分析" /></el-form-item>
              <el-form-item label="证书"><el-input v-model="profileForm.certificates" placeholder="如：英语四级、执业药师资格" /></el-form-item>
              <el-form-item label="经历摘要"><el-input v-model="profileForm.internship_experience" type="textarea" :rows="3" placeholder="填写实习、项目、竞赛、科研经历摘要" /></el-form-item>
              <el-form-item><el-button type="primary" :loading="profileSaving" @click="handleSaveProfile">{{ profileSaving ? '保存中...' : '保存信息' }}</el-button></el-form-item>
            </el-form>
          </el-card>
        </div>

        <div v-if="activeTab === 'security'" class="tab-content">
          <h2 class="content-title">账号安全</h2>
          <el-card class="info-card" shadow="never">
            <div class="security-item">
              <div class="security-info"><span class="security-label">登录密码</span><span class="security-desc">修改后需要重新登录</span></div>
              <el-button size="small" type="primary" plain @click="openPasswordDialog">修改密码</el-button>
            </div>
          </el-card>
        </div>
      </main>
    </div>

    <input ref="avatarInputRef" type="file" accept="image/jpeg,image/png,image/gif,image/webp" style="display: none" @change="handleAvatarChange" />

    <el-dialog v-model="usernameDialogVisible" title="修改用户名" width="420px" :close-on-click-modal="false">
      <el-form label-width="80px"><el-form-item label="新用户名"><el-input v-model="newUsername" placeholder="请输入新用户名" :minlength="3" :maxlength="64" /></el-form-item></el-form>
      <template #footer><el-button @click="usernameDialogVisible = false">取消</el-button><el-button type="primary" :loading="usernameSubmitting" @click="handleChangeUsername">确认修改</el-button></template>
    </el-dialog>

    <el-dialog v-model="passwordDialogVisible" title="修改密码" width="420px" :close-on-click-modal="false">
      <el-form label-width="80px">
        <el-form-item label="旧密码"><el-input v-model="passwordForm.old_password" type="password" placeholder="请输入旧密码" show-password /></el-form-item>
        <el-form-item label="新密码"><el-input v-model="passwordForm.new_password" type="password" placeholder="请输入新密码（至少6位）" show-password /></el-form-item>
        <el-form-item label="确认密码"><el-input v-model="passwordForm.confirm_password" type="password" placeholder="再次输入新密码" show-password /></el-form-item>
      </el-form>
      <template #footer><el-button @click="passwordDialogVisible = false">取消</el-button><el-button type="primary" :loading="passwordSubmitting" @click="handleChangePassword">确认修改</el-button></template>
    </el-dialog>
  </div>
</template>

<style scoped>
.profile-page {
  display: flex;
  flex-direction: column;
  height: 100%;
  overflow: hidden;
  background: #f8fbff;
}

.profile-body {
  display: flex;
  flex: 1;
  min-height: 0;
  overflow: hidden;
}

.profile-nav {
  position: relative;
  width: var(--sidebar-width);
  flex-shrink: 0;
  padding: 22px 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
  overflow: hidden;
  border-right: 1px solid #e9eef7;
  background: #ffffff;
  box-shadow: 1px 0 0 rgba(255, 255, 255, 0.85) inset;
}

.profile-nav::before {
  content: "";
  position: absolute;
  left: -88px;
  bottom: -96px;
  width: 220px;
  height: 220px;
  border-radius: 50%;
  background: rgba(210, 234, 252, 0.65);
  pointer-events: none;
}

.profile-nav::after {
  content: "";
  position: absolute;
  left: 44px;
  bottom: 258px;
  width: 110px;
  height: 88px;
  opacity: 0.45;
  pointer-events: none;
  background-image: radial-gradient(#9ec8f5 1.5px, transparent 1.5px);
  background-size: 18px 18px;
}

.nav-item {
  position: relative;
  z-index: 1;
  height: 48px;
  margin: 0 14px;
  padding: 0 20px;
  display: flex;
  align-items: center;
  gap: 12px;
  cursor: pointer;
  border-radius: 14px;
  border-left: none;
  color: #667085;
  font-size: 15px;
  font-weight: 500;
  transition: all 0.22s ease;
}

.nav-item:hover {
  color: #4f46e5;
  background: #f3f6ff;
}

.nav-item.active {
  color: #4f46e5;
  background: #eef2ff;
  box-shadow: none;
  font-weight: 700;
}

.nav-item :deep(.el-icon) {
  color: currentColor;
}

.profile-content {
  position: relative;
  flex: 1;
  min-width: 0;
  overflow-y: auto;
  overflow-x: hidden;
  background-color: #f8fbff;
  background-image: radial-gradient(rgba(96, 165, 250, 0.18) 1.5px, transparent 1.5px);
  background-size: 18px 18px;
  background-position: calc(100% - 170px) 360px;
  background-repeat: no-repeat;
}

.profile-content::before {
  content: "";
  position: absolute;
  right: -92px;
  top: -122px;
  width: 330px;
  height: 330px;
  border-radius: 50%;
  background: rgba(255, 226, 211, 0.55);
  pointer-events: none;
}

.profile-content::after {
  content: "";
  position: absolute;
  right: -120px;
  bottom: -130px;
  width: 390px;
  height: 390px;
  border-radius: 50%;
  background: rgba(214, 238, 255, 0.75);
  pointer-events: none;
}

.tab-content {
  position: relative;
  z-index: 1;
  width: min(760px, calc(100% - 48px));
  margin: 0 auto;
  padding: 42px 0 72px;
}

.content-title {
  position: relative;
  margin: 0 0 24px;
  padding-left: 16px;
  color: #111827;
  font-size: 28px;
  line-height: 1.2;
  font-weight: 800;
  letter-spacing: 0;
}

.content-title::before {
  content: "";
  position: absolute;
  left: 0;
  top: 6px;
  width: 5px;
  height: 24px;
  border-radius: 999px;
  background: var(--theme-gradient);
}

.small-title {
  margin-top: 34px;
}

.info-card {
  margin-bottom: 22px;
  border: 1px solid #e6ebf3;
  border-radius: 20px;
  overflow: hidden;
  background: #ffffff;
  box-shadow:
    0 18px 38px rgba(15, 23, 42, 0.06),
    0 1px 0 rgba(255, 255, 255, 0.7) inset;
}

.info-card :deep(.el-card__body) {
  padding: 24px 28px;
}

.avatar-section {
  min-height: 150px;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 14px;
  padding: 18px 0;
}

.avatar-wrapper {
  position: relative;
  cursor: pointer;
  border-radius: 50%;
  box-shadow: 0 14px 28px rgba(83, 74, 183, 0.18);
}

.avatar-wrapper :deep(.el-avatar) {
  border: 5px solid rgba(255, 255, 255, 0.95);
  background: #534ab7 !important;
  color: #fff;
  font-size: 28px;
  font-weight: 700;
}

.avatar-overlay {
  position: absolute;
  inset: 0;
  border-radius: 50%;
  background: rgba(83, 74, 183, 0.68);
  display: flex;
  align-items: center;
  justify-content: center;
  color: #fff;
  opacity: 0;
  transition: opacity 0.22s ease;
}

.avatar-overlay.uploading,
.avatar-wrapper:hover .avatar-overlay {
  opacity: 1;
}

.avatar-hint {
  color: #8b98aa;
  font-size: 13px;
  text-align: center;
}

.info-list {
  display: flex;
  flex-direction: column;
}

.info-item {
  min-height: 50px;
  display: grid;
  grid-template-columns: 88px minmax(0, 1fr) auto;
  align-items: center;
  gap: 14px;
  border-bottom: 1px solid rgba(226, 232, 240, 0.9);
}

.info-item:last-child {
  border-bottom: none;
}

.info-label {
  min-width: 0;
  color: #64748b;
  font-size: 15px;
  font-weight: 500;
}

.info-label.strong,
.strong {
  color: #1f2937;
  font-weight: 700;
}

.info-value {
  min-width: 0;
  color: #111827;
  font-size: 15px;
  font-weight: 500;
}

.info-item :deep(.el-button.is-text) {
  color: #fff;
  font-weight: 600;
}

.info-item :deep(.el-button.is-text:hover),
.info-item :deep(.el-button.is-text:focus) {
  color: #fff;
}

.info-item :deep(.el-tag) {
  width: fit-content;
  border: none;
  border-radius: 8px;
  color: #4f46e5;
  background: #eef2ff;
}

.ai-item {
  min-height: 64px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  border-bottom: none;
}

.ai-info {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-right: 24px;
}

.ai-desc {
  color: #8b98aa;
  font-size: 13px;
  line-height: 1.6;
}

.profile-form {
  padding-right: 0;
}

.profile-form :deep(.el-form-item) {
  margin-bottom: 18px;
}

.profile-form :deep(.el-form-item__label) {
  color: #64748b;
  font-weight: 600;
}

.profile-form :deep(.el-input__wrapper),
.profile-form :deep(.el-select__wrapper),
.profile-form :deep(.el-textarea__inner) {
  border-radius: 10px;
  background: #ffffff;
  box-shadow: 0 0 0 1px #dfe5ef inset;
}

.profile-form :deep(.el-input__wrapper:hover),
.profile-form :deep(.el-select__wrapper:hover),
.profile-form :deep(.el-textarea__inner:hover) {
  box-shadow: 0 0 0 1px rgba(79, 70, 229, 0.55) inset;
}

.profile-form :deep(.el-button--primary),
.security-item :deep(.el-button--primary),
.profile-form :deep(.el-button--primary.is-plain) {
  border: none;
  border-radius: 10px;
  background: var(--theme-gradient);
  color: #fff;
  font-weight: 700;
  box-shadow: 0 12px 24px rgba(79, 70, 229, 0.18);
}

.security-item {
  min-height: 68px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 20px;
}

.security-info {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.security-label {
  color: #111827;
  font-size: 15px;
  font-weight: 700;
}

.security-desc {
  color: #8b98aa;
  font-size: 13px;
}

:deep(.el-button--primary) {
  border: none;
  background: var(--theme-gradient);
  box-shadow: 0 12px 24px rgba(79, 70, 229, 0.18);
}

:deep(.el-button--primary:hover),
:deep(.el-button--primary:focus) {
  background: var(--theme-gradient-hover);
}

:deep(.el-dialog) {
  border-radius: 18px;
}

:deep(.el-dialog__header) {
  padding: 22px 24px 10px;
}

:deep(.el-dialog__body) {
  padding: 18px 24px;
}

:deep(.el-dialog__footer) {
  padding: 10px 24px 22px;
}

@media (max-width: 900px) {
  .profile-nav {
    width: var(--sidebar-width);
  }

  .tab-content {
    width: min(680px, calc(100% - 32px));
    padding-top: 30px;
  }

  .info-item {
    grid-template-columns: 76px minmax(0, 1fr) auto;
  }
}

@media (max-width: 680px) {
  .profile-body {
    flex-direction: column;
  }

  .profile-nav {
    width: 100%;
    height: auto;
    flex-direction: row;
    padding: 10px;
    overflow-x: auto;
    border-right: none;
    border-bottom: 1px solid rgba(180, 198, 230, 0.28);
  }

  .nav-item {
    flex-shrink: 0;
    margin: 0;
  }

  .tab-content {
    width: calc(100% - 28px);
    padding: 24px 0 48px;
  }

  .content-title {
    font-size: 24px;
  }

  .info-card :deep(.el-card__body) {
    padding: 20px;
  }

  .info-item {
    grid-template-columns: 72px minmax(0, 1fr);
  }

  .info-item :deep(.el-button) {
    grid-column: 2;
    justify-self: start;
  }
}
</style>
