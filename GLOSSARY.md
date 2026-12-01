# store_scope 生态

store_scope 及其配套包（`listenable_kit`、`ui_state_kit`）共用的领域语言：作用域内的对象怎么创建和释放，界面怎么跟着数据和可见性刷新。

## Language

### 可见性

**可见（visible）**:
一棵 widget 子树此刻是否真的显示在屏幕上，是一个只有两个取值的状态。
_Avoid_: 生命周期、active、resumed

**门控（gating）**:
不可见时把上游的变化挡在监听方之外，恢复可见时只补发一次最新值。上游本身照常运行，不受影响。
_Avoid_: 暂停、pause、挂起上游

**前台（foreground）**:
App 此刻是否在前台运行，是「可见」的条件之一，也可以单独使用。只有 App 被切走或即将退出时才算不在前台；被来电、系统弹窗短暂打断不算。
_Avoid_: active、resumed、App 生命周期
