import { observer, useService } from '@rabjs/react';
import { CalendarDays, ChevronDown } from 'lucide-react';
import { HomeService } from '../../pages/home/home.service';
import type { TransferFilter, TimeFilter } from '../../pages/home/transfer-view';

const filters: [TransferFilter, string][] = [
  ['all', '全部'],
  ['file', '文件'],
  ['image', '图片'],
  ['text', '文字'],
];

function FilterTabs() {
  const store = useService(HomeService);
  return (
    <div className="record-tools">
      <h2>
        传输记录<span>{store.filteredTransfers.length}</span>
      </h2>
      <div className="type-filters" role="group" aria-label="筛选传输记录">
        {filters.map(([key, label]) => (
          <button
            key={key}
            type="button"
            aria-pressed={store.filter === key}
            onClick={() => store.setTypeFilter(key)}
          >
            {label}
          </button>
        ))}
      </div>
      <div className="time-filter">
        <CalendarDays size={15} />
        <select
          aria-label="时间范围"
          value={store.timeFilter}
          onChange={(e) => store.setTimeFilter(e.target.value as TimeFilter)}
        >
          <option value="all">全部时间</option>
          <option value="today">今天</option>
          <option value="week">近 7 天</option>
          <option value="month">近 30 天</option>
        </select>
        <ChevronDown size={14} />
      </div>
    </div>
  );
}

export default observer(FilterTabs);
