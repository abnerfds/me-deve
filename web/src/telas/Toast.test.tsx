import { act, render, screen } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';
import { Toast } from './Toast';

describe('Toast', () => {
  it('some sozinho em 5 segundos', () => {
    vi.useFakeTimers();
    const aoSumir = vi.fn();
    render(<Toast mensagem="Link reenviado" aoSumir={aoSumir} />);

    expect(screen.getByRole('status')).toHaveTextContent('Link reenviado');
    act(() => vi.advanceTimersByTime(4999));
    expect(aoSumir).not.toHaveBeenCalled();
    act(() => vi.advanceTimersByTime(1));
    expect(aoSumir).toHaveBeenCalledOnce();
    vi.useRealTimers();
  });
});
