<script setup lang="ts">
import { computed, nextTick, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import type { FormInstance, FormRules } from 'element-plus'
import { useAuthStore } from '@/stores/auth'

type AuthMode = 'login' | 'register'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()

const loginFormRef = ref<FormInstance>()
const registerFormRef = ref<FormInstance>()
const loading = ref(false)
const errorMsg = ref('')

const activeMode = computed<AuthMode>(() => route.path.startsWith('/register') ? 'register' : 'login')

const loginForm = reactive({
  username: '',
  password: '',
})

const registerForm = reactive({
  username: '',
  email: '',
  password: '',
  confirmPassword: '',
})

const loginRules: FormRules = {
  username: [
    { required: true, message: '请输入用户名', trigger: 'blur' },
    { min: 3, max: 30, message: '用户名长度为 3-30 个字符', trigger: 'blur' },
  ],
  password: [
    { required: true, message: '请输入密码', trigger: 'blur' },
    { min: 6, max: 50, message: '密码长度至少 6 个字符', trigger: 'blur' },
  ],
}

const validatePassword = (_rule: any, value: string, callback: (error?: Error) => void) => {
  if (!value) return callback(new Error('请输入密码'))
  if (value.length < 6) return callback(new Error('密码长度至少 6 个字符'))
  return callback()
}

const validateConfirmPassword = (_rule: any, value: string, callback: (error?: Error) => void) => {
  if (!value) return callback(new Error('请再次输入密码'))
  if (value !== registerForm.password) return callback(new Error('两次输入的密码不一致'))
  return callback()
}

const registerRules: FormRules = {
  username: [
    { required: true, message: '请输入用户名', trigger: 'blur' },
    { min: 3, max: 30, message: '用户名长度为 3-30 个字符', trigger: 'blur' },
  ],
  email: [
    { required: true, message: '请输入邮箱', trigger: 'blur' },
    { type: 'email', message: '请输入正确的邮箱格式', trigger: 'blur' },
  ],
  password: [{ required: true, validator: validatePassword, trigger: 'blur' }],
  confirmPassword: [{ required: true, validator: validateConfirmPassword, trigger: 'blur' }],
}

const pageTitle = computed(() => (activeMode.value === 'login' ? '智能面试助手' : '创建账号'))
const pageSubtitle = computed(() =>
  activeMode.value === 'login' ? 'AI 驱动的智能面试平台' : '开启你的智能面试之旅',
)

watch(activeMode, async () => {
  errorMsg.value = ''
  await nextTick()
  loginFormRef.value?.clearValidate()
  registerFormRef.value?.clearValidate()
})

function switchMode(mode: AuthMode) {
  if (loading.value || activeMode.value === mode) return
  router.push({
    path: mode === 'login' ? '/login' : '/register',
    query: route.query.redirect ? { redirect: route.query.redirect } : undefined,
  })
}

async function handleLogin() {
  if (!loginFormRef.value) return
  try {
    await loginFormRef.value.validate()
  } catch {
    return
  }

  loading.value = true
  errorMsg.value = ''
  try {
    await authStore.login({ username: loginForm.username, password: loginForm.password })
    router.push((route.query.redirect as string) || '/')
  } catch (err: any) {
    errorMsg.value = err?.response?.data?.message || err?.response?.data?.detail || '登录失败，请重试'
  } finally {
    loading.value = false
  }
}

async function handleRegister() {
  if (!registerFormRef.value) return
  try {
    await registerFormRef.value.validate()
  } catch {
    return
  }

  loading.value = true
  errorMsg.value = ''
  try {
    await authStore.register({
      username: registerForm.username,
      email: registerForm.email,
      password: registerForm.password,
      confirm_password: registerForm.confirmPassword,
    })
    await authStore.login({ username: registerForm.username, password: registerForm.password })
    router.push('/')
  } catch (err: any) {
    errorMsg.value = err?.response?.data?.detail || err?.response?.data?.message || '注册失败，请重试'
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <div class="auth-page">
    <div class="auth-bg-shape auth-shape-left" />
    <div class="auth-bg-shape auth-shape-top" />
    <div class="auth-bg-shape auth-shape-right" />
    <div class="auth-bg-dot auth-dot-left" />
    <div class="auth-bg-dot auth-dot-right" />

    <main class="auth-card" aria-label="智能面试助手账号入口">
      <section class="auth-visual-panel" aria-hidden="true">
        <img class="auth-visual-img" src="/login-illustration.png" alt="" />
      </section>

      <section class="auth-content-panel" :class="{ 'is-register': activeMode === 'register' }">
        <div class="auth-form-box">
          <header class="auth-heading">
            <img class="auth-brand-logo" src="/logo.png" alt="智能面试助手" />
            <transition name="auth-heading-switch" mode="out-in">
              <div :key="activeMode" class="auth-title-wrap">
                <h1 class="auth-title">{{ pageTitle }}</h1>
                <p class="auth-subtitle">{{ pageSubtitle }}</p>
              </div>
            </transition>
          </header>

          <div class="auth-form-stage">
            <el-form
              ref="loginFormRef"
              :model="loginForm"
              :rules="loginRules"
              class="auth-form auth-form-panel auth-login-panel"
              :class="{ active: activeMode === 'login' }"
              @submit.prevent="handleLogin"
            >
              <el-form-item prop="username">
                <el-input
                  v-model="loginForm.username"
                  input-id="login-username"
                  name="username"
                  autocomplete="username"
                  placeholder="请输入用户名"
                  :prefix-icon="'User'"
                  size="large"
                />
              </el-form-item>

              <el-form-item prop="password">
                <el-input
                  v-model="loginForm.password"
                  type="password"
                  input-id="login-password"
                  name="password"
                  autocomplete="current-password"
                  placeholder="请输入密码"
                  :prefix-icon="'Lock'"
                  size="large"
                  show-password
                  @keyup.enter="handleLogin"
                />
              </el-form-item>

              <el-alert
                v-if="errorMsg && activeMode === 'login'"
                :title="errorMsg"
                type="error"
                show-icon
                :closable="false"
                class="auth-error"
              />

              <el-form-item class="auth-action-item">
                <el-button
                  type="primary"
                  size="large"
                  class="auth-primary-btn"
                  :loading="loading && activeMode === 'login'"
                  @click="handleLogin"
                >
                  登录
                </el-button>
              </el-form-item>
            </el-form>

            <el-form
              ref="registerFormRef"
              :model="registerForm"
              :rules="registerRules"
              class="auth-form auth-form-panel auth-register-panel"
              :class="{ active: activeMode === 'register' }"
              @submit.prevent="handleRegister"
            >
              <el-form-item prop="username">
                <el-input
                  v-model="registerForm.username"
                  input-id="register-username"
                  name="username"
                  autocomplete="username"
                  placeholder="请输入用户名"
                  :prefix-icon="'User'"
                  size="large"
                />
              </el-form-item>

              <el-form-item prop="email">
                <el-input
                  v-model="registerForm.email"
                  input-id="register-email"
                  name="email"
                  autocomplete="email"
                  placeholder="请输入邮箱"
                  :prefix-icon="'Message'"
                  size="large"
                />
              </el-form-item>

              <el-form-item prop="password">
                <el-input
                  v-model="registerForm.password"
                  type="password"
                  input-id="register-password"
                  name="password"
                  autocomplete="new-password"
                  placeholder="请输入密码（至少6位）"
                  :prefix-icon="'Lock'"
                  size="large"
                  show-password
                />
              </el-form-item>

              <el-form-item prop="confirmPassword">
                <el-input
                  v-model="registerForm.confirmPassword"
                  type="password"
                  input-id="register-confirm-password"
                  name="confirmPassword"
                  autocomplete="new-password"
                  placeholder="请再次输入密码"
                  :prefix-icon="'Lock'"
                  size="large"
                  show-password
                  @keyup.enter="handleRegister"
                />
              </el-form-item>

              <el-alert
                v-if="errorMsg && activeMode === 'register'"
                :title="errorMsg"
                type="error"
                show-icon
                :closable="false"
                class="auth-error"
              />

              <el-form-item class="auth-action-item">
                <el-button
                  type="primary"
                  size="large"
                  class="auth-primary-btn"
                  :loading="loading && activeMode === 'register'"
                  @click="handleRegister"
                >
                  注册
                </el-button>
              </el-form-item>
            </el-form>
          </div>

          <div class="auth-footer">
            <template v-if="activeMode === 'login'">
              <span>还没有账号？</span>
              <button type="button" @click="switchMode('register')">立即注册</button>
            </template>
            <template v-else>
              <span>已有账号？</span>
              <button type="button" @click="switchMode('login')">立即登录</button>
            </template>
          </div>
        </div>
      </section>
    </main>
  </div>
</template>

<style scoped>
.auth-page {
  position: fixed;
  inset: 0;
  z-index: 0;
  width: 100vw;
  height: 100vh;
  overflow: hidden;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: clamp(28px, 5vh, 58px) clamp(24px, 5vw, 92px);
  background:
    radial-gradient(circle at 50% 0%, rgba(114, 128, 255, 0.12), transparent 34%),
    linear-gradient(135deg, #f7fbff 0%, #f8f9ff 46%, #fff8f3 100%);
  color: #132348;
}

.auth-bg-shape {
  position: absolute;
  border-radius: 999px;
  pointer-events: none;
  opacity: 0.58;
  filter: blur(1px);
}

.auth-shape-left {
  width: 420px;
  height: 420px;
  left: -160px;
  bottom: -130px;
  background: linear-gradient(135deg, #dfe7ff, #d7f5ee);
}

.auth-shape-top {
  width: 300px;
  height: 300px;
  right: 110px;
  top: -150px;
  background: linear-gradient(135deg, #d6f5ef, #eef8ff);
}

.auth-shape-right {
  width: 360px;
  height: 360px;
  right: -120px;
  bottom: -120px;
  background: linear-gradient(135deg, #ffe3d3, #f4dcff);
}

.auth-bg-dot {
  position: absolute;
  width: 140px;
  height: 90px;
  opacity: 0.25;
  pointer-events: none;
  background-image: radial-gradient(#a9b8ff 2px, transparent 2px);
  background-size: 24px 24px;
}

.auth-dot-left {
  left: 44px;
  top: 76px;
}

.auth-dot-right {
  right: 180px;
  bottom: 90px;
}

.auth-card {
  position: relative;
  z-index: 2;
  width: min(1160px, calc(100vw - 180px));
  height: min(620px, calc(100vh - 92px));
  min-height: 580px;
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(460px, 1fr);
  overflow: hidden;
  border-radius: 28px;
  background: rgba(255, 255, 255, 0.9);
  border: 1px solid rgba(198, 211, 235, 0.75);
  box-shadow:
    0 36px 90px rgba(71, 91, 140, 0.14),
    0 12px 30px rgba(71, 91, 140, 0.08);
  backdrop-filter: blur(20px);
}

.auth-visual-panel {
  position: relative;
  overflow: hidden;
  display: flex;
  align-items: center;
  justify-content: center;
  min-width: 0;
  background: #edf6ff;
}

.auth-visual-panel::after {
  content: "";
  position: absolute;
  inset: 0;
  z-index: 2;
  pointer-events: none;
  background:
    linear-gradient(90deg, rgba(255, 255, 255, 0) 82%, rgba(255, 255, 255, 0.2) 100%),
    linear-gradient(180deg, rgba(255, 255, 255, 0.08), transparent 28%);
}

.auth-visual-img {
  width: 100% !important;
  height: 100% !important;
  max-width: none !important;
  max-height: none !important;
  object-fit: cover !important;
  object-position: 47% 50% !important;
  display: block;
  user-select: none;
  pointer-events: none;
}

.auth-content-panel {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 54px 76px;
  background: radial-gradient(circle at 50% 30%, rgba(255, 255, 255, 0.98), rgba(255, 255, 255, 0.88));
}

.auth-form-box {
  width: 100%;
  max-width: 390px;
  text-align: center;
}

.auth-heading {
  min-height: 188px;
}

.auth-brand-logo {
  display: block;
  width: 56px !important;
  height: 56px !important;
  max-width: 56px !important;
  max-height: 56px !important;
  margin: 0 auto 22px;
  object-fit: cover;
  border-radius: 16px;
  box-shadow: 0 14px 30px rgba(55, 112, 235, 0.22);
}

.auth-title-wrap {
  min-height: 110px;
}

.auth-title {
  margin: 0;
  color: #132348;
  font-size: 36px;
  line-height: 1.16;
  font-weight: 800;
  letter-spacing: 1px;
}

.auth-subtitle {
  position: relative;
  margin: 13px 0 0;
  color: #7f8ca8;
  font-size: 16px;
  letter-spacing: 0.5px;
}

.auth-subtitle::before,
.auth-subtitle::after {
  content: "";
  display: inline-block;
  width: 30px;
  height: 1px;
  margin: 0 10px 5px;
  background: linear-gradient(90deg, transparent, #b8c4db);
}

.auth-subtitle::after {
  background: linear-gradient(90deg, #b8c4db, transparent);
}

.auth-heading-switch-enter-active,
.auth-heading-switch-leave-active {
  transition: opacity 0.18s ease, transform 0.18s ease;
}

.auth-heading-switch-enter-from {
  opacity: 0;
  transform: translateY(8px);
}

.auth-heading-switch-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}

.auth-form-stage {
  position: relative;
  height: 276px;
}

.auth-form {
  width: 100%;
}

.auth-form-panel {
  position: absolute;
  inset: 0;
  opacity: 0;
  pointer-events: none;
  transform: translateX(18px);
  transition: opacity 0.24s ease, transform 0.24s ease;
}

.auth-form-panel.active {
  opacity: 1;
  pointer-events: auto;
  transform: translateX(0);
}

.auth-content-panel.is-register .auth-form-panel:not(.active) {
  transform: translateX(-18px);
}

.auth-form :deep(.el-form-item) {
  margin-bottom: 13px;
}

.auth-register-panel :deep(.el-form-item) {
  margin-bottom: 10px;
}

.auth-form :deep(.el-input) {
  height: 50px;
}

.auth-register-panel :deep(.el-input) {
  height: 46px;
}

.auth-form :deep(.el-input__wrapper) {
  height: 50px;
  border-radius: 13px;
  background: rgba(255, 255, 255, 0.86);
  box-shadow: 0 0 0 1px #dbe4f2 inset;
  padding: 0 18px;
  transition: box-shadow 0.22s ease, background 0.22s ease;
}

.auth-register-panel :deep(.el-input__wrapper) {
  height: 46px;
  border-radius: 12px;
}

.auth-form :deep(.el-input__wrapper:hover) {
  box-shadow: 0 0 0 1px #c8d5ef inset;
}

.auth-form :deep(.el-input__wrapper.is-focus) {
  box-shadow:
    0 0 0 1px #82a9ff inset,
    0 0 0 4px rgba(93, 99, 255, 0.08);
}

.auth-form :deep(.el-input__inner) {
  color: #26334d;
  font-size: 15px;
}

.auth-form :deep(.el-input__inner::placeholder) {
  color: #a8b2c4;
}

.auth-form :deep(.el-input__prefix),
.auth-form :deep(.el-input__suffix) {
  color: #8f9db8;
}

.auth-error {
  margin-bottom: 13px;
  border-radius: 12px;
}

.auth-action-item {
  margin-bottom: 0 !important;
}

.auth-primary-btn {
  width: 100%;
  height: 52px;
  border: none;
  border-radius: 14px;
  color: #fff;
  font-size: 17px;
  font-weight: 700;
  letter-spacing: 2px;
  background: linear-gradient(135deg, #5d63ff 0%, #2d9df4 56%, #28d2d3 100%) !important;
  box-shadow: 0 16px 28px rgba(50, 119, 235, 0.25);
  transition: transform 0.2s ease, box-shadow 0.2s ease, filter 0.2s ease;
}

.auth-register-panel .auth-primary-btn {
  height: 48px;
}

.auth-primary-btn:hover,
.auth-primary-btn:focus {
  border: none;
  color: #fff;
  transform: translateY(-2px);
  filter: saturate(1.05);
  background: linear-gradient(135deg, #666cff 0%, #35a5f6 56%, #31d8d9 100%) !important;
  box-shadow: 0 20px 36px rgba(50, 119, 235, 0.32);
}

.auth-footer {
  min-height: 24px;
  margin-top: 18px;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  color: #8793aa;
  font-size: 15px;
}

.auth-footer button {
  padding: 0;
  border: none;
  background: transparent;
  color: #3f6cff;
  font-size: 15px;
  font-weight: 700;
  cursor: pointer;
}

.auth-footer button:hover {
  color: #2458ff;
  text-decoration: underline;
}

:global(html.dark) .auth-page,
:global(html.theme-dark) .auth-page,
:global(body.dark) .auth-page,
:global(body.theme-dark) .auth-page {
  background:
    radial-gradient(circle at 50% 0%, rgba(99, 102, 241, 0.18), transparent 34%),
    linear-gradient(135deg, #101425 0%, #111827 52%, #14111f 100%);
}

:global(html.dark) .auth-card,
:global(html.theme-dark) .auth-card,
:global(body.dark) .auth-card,
:global(body.theme-dark) .auth-card {
  background: rgba(22, 24, 34, 0.86);
  border-color: rgba(148, 163, 184, 0.16);
}

:global(html.dark) .auth-content-panel,
:global(html.theme-dark) .auth-content-panel,
:global(body.dark) .auth-content-panel,
:global(body.theme-dark) .auth-content-panel {
  background: rgba(22, 24, 34, 0.88);
}

:global(html.dark) .auth-title,
:global(html.theme-dark) .auth-title,
:global(body.dark) .auth-title,
:global(body.theme-dark) .auth-title {
  color: #f3f4f6;
}

@media (max-width: 1100px) {
  .auth-card {
    width: min(92vw, 720px);
    height: auto;
    min-height: auto;
    grid-template-columns: 1fr;
  }

  .auth-visual-panel {
    display: none;
  }

  .auth-content-panel {
    padding: 58px 56px;
  }
}

@media (max-width: 560px) {
  .auth-page {
    padding: 18px;
  }

  .auth-card {
    width: 100%;
    border-radius: 22px;
  }

  .auth-content-panel {
    padding: 42px 28px;
  }

  .auth-heading {
    min-height: 170px;
  }

  .auth-title {
    font-size: 30px;
  }

  .auth-subtitle {
    font-size: 14px;
  }

  .auth-subtitle::before,
  .auth-subtitle::after {
    width: 20px;
    margin-inline: 8px;
  }
}
</style>
