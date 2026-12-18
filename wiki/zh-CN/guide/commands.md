---
outline: [2, 3]
description: "SakuraMedia 后端容器常用 CLI 运维命令：忘记密码交互式重置、任务诊断与脚本化维护参考。"
---

# CLI 常用命令

以下维护命令均在后端容器内以 `app` 用户执行（假设容器名为 `sakuramedia`）。日常运维绝大多数操作都可以在桌面客户端「任务中心」和「系统设置」里点鼠标完成，CLI 主要用于忘记密码救急或脚本化维护。

---

## 账号救急

### 重置账号密码 {#重置账号}

忘记登录用户名或密码时，直接重建单用户凭据并清空所有旧设备的登录会话：

```bash
# 交互式输入新用户名与密码
docker exec -it --user app -w /app sakuramedia python -m src.start.commands reset-account

# 或直接通过参数指定
docker exec --user app -w /app sakuramedia python -m src.start.commands reset-account \
  --username admin --password 'your-strong-password'
```

---

## 手动触发后台任务 (`aps`)

`aps` 命令组会自动挂载全部 25 项内置任务及已启用插件注册的任务，触发后同样会进入客户端「任务中心」实时展示进度：

```bash
# 查看当前所有可触发的任务子命令列表
docker exec --user app -w /app sakuramedia python -m src.start.commands aps --help

# 常用手动触发示例
docker exec --user app -w /app sakuramedia python -m src.start.commands aps sync-subscribed-actor-movies
docker exec --user app -w /app sakuramedia python -m src.start.commands aps auto-download-subscribed-movies
docker exec --user app -w /app sakuramedia python -m src.start.commands aps scan-media-files
docker exec --user app -w /app sakuramedia python -m src.start.commands aps auto-scan-external-libraries
docker exec --user app -w /app sakuramedia python -m src.start.commands aps backfill-media-content-hashes
docker exec --user app -w /app sakuramedia python -m src.start.commands aps backfill-movie-summaries
docker exec --user app -w /app sakuramedia python -m src.start.commands aps translate-movies
docker exec --user app -w /app sakuramedia python -m src.start.commands aps claim-media-points
docker exec --user app -w /app sakuramedia python -m src.start.commands aps generate-media-thumbnails
docker exec --user app -w /app sakuramedia python -m src.start.commands aps index-image-search
docker exec --user app -w /app sakuramedia python -m src.start.commands aps sync-strm-export
```

---

## 插件管理 (`plugins`) {#插件管理}

```bash
# 查看已安装插件与启用状态
docker exec --user app -w /app sakuramedia python -m src.start.commands plugins list

# 从容器内路径安装 zip 包或插件目录（默认安装后自动启用，加 --no-enable 可仅安装不启用）
docker exec --user app -w /app sakuramedia python -m src.start.commands plugins install /data/plugin.zip

# 启用 / 停用 / 卸载指定插件
docker exec --user app -w /app sakuramedia python -m src.start.commands plugins enable <plugin_id>
docker exec --user app -w /app sakuramedia python -m src.start.commands plugins disable <plugin_id>
docker exec --user app -w /app sakuramedia python -m src.start.commands plugins remove <plugin_id>

# 开发调试：校验插件目录结构、manifest 与多语言包格式
docker exec --user app -w /app sakuramedia python -m src.start.commands plugins check /path/to/plugin_dir

# 清理指定插件在影片或演员字段上的归属锁（卸载特定元数据插件后需要释放字段写权限时使用）
docker exec --user app -w /app sakuramedia python -m src.start.commands plugins clear-field-owners \
  --entity movie --plugin-id <plugin_id>
```

通过 CLI 安装、启停或卸载插件后，执行 `docker restart sakuramedia` 让新插件表在服务进程内生效。

---

## 数据库与底层维护

正常启动容器时入口脚本会自动完成等待数据库与迁移，仅在手动排障时按需调用：

```bash
# 等待 PostgreSQL 就绪并自举持久化运行密钥
docker exec --user app -w /app sakuramedia python -m src.start.commands wait-db --timeout 60 --interval 2

# 初始化全新数据库或执行增量结构迁移
docker exec --user app -w /app sakuramedia python -m src.start.commands initdb
docker exec --user app -w /app sakuramedia python -m src.start.commands migrate

# 为存量缺少竖版薄封面的影片补裁薄封面
docker exec --user app -w /app sakuramedia python -m src.start.commands backfill-movie-thin-cover-images
```
