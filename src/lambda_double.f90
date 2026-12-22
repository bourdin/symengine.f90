module symengine_lambda_double

! Wrapper for LambdaRealDoubleVisitor, which turns symbolic expressions into a
! numerical function:
!
!     type(LambdaRealDoubleVisitor) :: f
!     call f%init([ptr(x), ptr(y)], [ptr(x**2 + y**2)])
!     call f%call(outs, [1.0d0, 2.0d0])          ! one point
!     call f%call_batch(outs, inps)              ! inps(2, n), outs(1, n)
!
! The names and the order of the arguments are those of the C API. The visitor
! owns a C++ object and cannot be copied. It uses internal scratch space when
! evaluating, so use one visitor per thread.
!
! See symengine_llvm for the visitors compiled with LLVM.

use iso_c_binding, only: c_int, c_long, c_double, c_size_t, c_ptr, c_null_ptr, c_associated
use symengine_interface
use symengine_basic
use exceptions

implicit none

type LambdaRealDoubleVisitor
    type(c_ptr), private :: ptr = c_null_ptr
    integer, private :: nin = 0, nout = 0
contains
    procedure, private :: lambda_init_ptr, lambda_init_basic
    generic :: init => lambda_init_ptr, lambda_init_basic
    procedure :: call => lambda_call
    procedure :: call_batch => lambda_call_batch
    procedure :: free => lambda_free
    procedure, private :: lambda_assign
    generic :: assignment(=) => lambda_assign
    final :: lambda_final
end type

private
public :: LambdaRealDoubleVisitor

contains

subroutine lambda_init_ptr(this, args, exprs, cse)
    class(LambdaRealDoubleVisitor), intent(inout) :: this
    type(c_ptr), dimension(:), intent(in) :: args, exprs
    logical, intent(in), optional :: cse

    type(c_ptr) :: vargs, vexprs
    integer(c_int) :: perform_cse, exception

    call this%free()
    perform_cse = 0
    if (present(cse)) perform_cse = merge(1_c_int, 0_c_int, cse)

    vargs = vecbasic_from_ptrs(args)
    vexprs = vecbasic_from_ptrs(exprs)
    this%ptr = c_lambda_real_double_visitor_new()
    exception = c_lambda_real_double_visitor_init(this%ptr, vargs, vexprs, perform_cse)
    call c_vecbasic_free(vargs)
    call c_vecbasic_free(vexprs)
    call handle_exception(int(exception, c_long))
    this%nin = size(args)
    this%nout = size(exprs)
end subroutine

subroutine lambda_init_basic(this, args, exprs, cse)
    class(LambdaRealDoubleVisitor), intent(inout) :: this
    class(Basic), dimension(:), intent(in) :: args, exprs
    logical, intent(in), optional :: cse
    integer :: i

    call this%init([(args(i)%ptr, i = 1, size(args))], &
                   [(exprs(i)%ptr, i = 1, size(exprs))], cse)
end subroutine

! Evaluates at one point
subroutine lambda_call(this, outs, inps)
    class(LambdaRealDoubleVisitor), intent(inout) :: this
    real(c_double), dimension(:), intent(out) :: outs
    real(c_double), dimension(:), intent(in) :: inps

    if (.not. c_associated(this%ptr)) error stop "LambdaRealDoubleVisitor: not initialized"
    if (size(inps) /= this%nin .or. size(outs) /= this%nout) then
        error stop "LambdaRealDoubleVisitor: arrays of the wrong size"
    end if
    call c_lambda_real_double_visitor_call(this%ptr, outs, inps)
end subroutine

! Evaluates at size(inps, 2) points, stored one per column
subroutine lambda_call_batch(this, outs, inps)
    class(LambdaRealDoubleVisitor), intent(inout) :: this
    real(c_double), dimension(:, :), intent(out) :: outs
    real(c_double), dimension(:, :), intent(in) :: inps

    if (.not. c_associated(this%ptr)) error stop "LambdaRealDoubleVisitor: not initialized"
    if (size(inps, 1) /= this%nin .or. size(outs, 1) /= this%nout .or. &
        size(inps, 2) /= size(outs, 2)) then
        error stop "LambdaRealDoubleVisitor: arrays of the wrong shape"
    end if
    call c_lambda_real_double_visitor_call_batch(this%ptr, outs, inps, size(inps, 2, c_size_t))
end subroutine

subroutine lambda_free(this)
    class(LambdaRealDoubleVisitor), intent(inout) :: this

    if (c_associated(this%ptr)) call c_lambda_real_double_visitor_free(this%ptr)
    this%ptr = c_null_ptr
    this%nin = 0
    this%nout = 0
end subroutine

subroutine lambda_final(this)
    type(LambdaRealDoubleVisitor), intent(inout) :: this
    call this%free()
end subroutine

subroutine lambda_assign(a, b)
    class(LambdaRealDoubleVisitor), intent(inout) :: a
    class(LambdaRealDoubleVisitor), intent(in) :: b
    error stop "LambdaRealDoubleVisitor: cannot be copied, call init instead"
end subroutine

end module
