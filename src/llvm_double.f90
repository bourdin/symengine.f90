module symengine_llvm

! Wrapper for LLVMDoubleVisitor, which compiles symbolic expressions into a
! numerical function with LLVM:
!
!     type(LLVMDoubleVisitor) :: f
!     procedure(llvm_double_function), pointer :: fn
!     call f%init([ptr(x), ptr(y)], [ptr(x**2 + y**2)])
!     call f%call(outs, [1.0d0, 2.0d0])          ! one point
!     call f%call_batch(outs, inps)              ! inps(2, n), outs(1, n)
!     call f%get_function(fn)                    ! the compiled function
!     call fn([1.0d0, 2.0d0], outs)
!
! This module is only available if SymEngine was built with LLVM. It is not
! part of the symengine module, so that programs that do not use it can be
! linked to any SymEngine.
!
! The names and the order of the arguments are those of the C API. The visitor
! owns a C++ object and cannot be copied.

use iso_c_binding, only: c_int, c_long, c_double, c_size_t, c_ptr, c_null_ptr, c_funptr, &
                         c_associated, c_f_procpointer
use symengine_interface
use symengine_basic
use exceptions

implicit none

type LLVMDoubleVisitor
    type(c_ptr), private :: ptr = c_null_ptr
    integer, private :: nin = 0, nout = 0
contains
    procedure, private :: llvm_init_ptr, llvm_init_basic
    generic :: init => llvm_init_ptr, llvm_init_basic
    procedure :: call => llvm_call
    procedure :: call_batch => llvm_call_batch
    procedure :: get_function => llvm_get_function
    procedure :: free => llvm_free
    procedure, private :: llvm_assign
    generic :: assignment(=) => llvm_assign
    final :: llvm_final
end type

! The function returned by get_function
abstract interface
    subroutine llvm_double_function(inps, outs) bind(c)
        import :: c_double
        real(c_double), dimension(*), intent(in) :: inps
        real(c_double), dimension(*), intent(out) :: outs
    end subroutine
end interface

interface
    type(c_ptr) function c_llvm_double_visitor_new() bind(c, name='llvm_double_visitor_new')
        import :: c_ptr
    end function
    integer(c_int) function c_llvm_double_visitor_init(self, args, exprs, perform_cse, opt_level) &
            bind(c, name='llvm_double_visitor_init')
        import :: c_int, c_ptr
        type(c_ptr), value :: self, args, exprs
        integer(c_int), value :: perform_cse, opt_level
    end function
    subroutine c_llvm_double_visitor_call(self, outs, inps) bind(c, name='llvm_double_visitor_call')
        import :: c_ptr, c_double
        type(c_ptr), value :: self
        real(c_double), dimension(*), intent(out) :: outs
        real(c_double), dimension(*), intent(in) :: inps
    end subroutine
    subroutine c_llvm_double_visitor_call_batch(self, outs, inps, npts) &
            bind(c, name='llvm_double_visitor_call_batch')
        import :: c_ptr, c_double, c_size_t
        type(c_ptr), value :: self
        real(c_double), dimension(*), intent(out) :: outs
        real(c_double), dimension(*), intent(in) :: inps
        integer(c_size_t), value :: npts
    end subroutine
    type(c_funptr) function c_llvm_double_visitor_get_function(self) &
            bind(c, name='llvm_double_visitor_get_function')
        import :: c_funptr, c_ptr
        type(c_ptr), value :: self
    end function
    subroutine c_llvm_double_visitor_free(self) bind(c, name='llvm_double_visitor_free')
        import :: c_ptr
        type(c_ptr), value :: self
    end subroutine
end interface

private
public :: LLVMDoubleVisitor, llvm_double_function

contains

subroutine llvm_init_ptr(this, args, exprs, cse, opt_level)
    class(LLVMDoubleVisitor), intent(inout) :: this
    type(c_ptr), dimension(:), intent(in) :: args, exprs
    logical, intent(in), optional :: cse
    integer, intent(in), optional :: opt_level

    type(c_ptr) :: vargs, vexprs
    integer(c_int) :: perform_cse, level, exception

    call this%free()
    perform_cse = 0
    if (present(cse)) perform_cse = merge(1_c_int, 0_c_int, cse)
    level = 3
    if (present(opt_level)) level = int(opt_level, c_int)

    vargs = vecbasic_from_ptrs(args)
    vexprs = vecbasic_from_ptrs(exprs)
    this%ptr = c_llvm_double_visitor_new()
    exception = c_llvm_double_visitor_init(this%ptr, vargs, vexprs, perform_cse, level)
    call c_vecbasic_free(vargs)
    call c_vecbasic_free(vexprs)
    call handle_exception(int(exception, c_long))
    this%nin = size(args)
    this%nout = size(exprs)
end subroutine

subroutine llvm_init_basic(this, args, exprs, cse, opt_level)
    class(LLVMDoubleVisitor), intent(inout) :: this
    class(Basic), dimension(:), intent(in) :: args, exprs
    logical, intent(in), optional :: cse
    integer, intent(in), optional :: opt_level
    integer :: i

    call this%init([(args(i)%ptr, i = 1, size(args))], &
                   [(exprs(i)%ptr, i = 1, size(exprs))], cse, opt_level)
end subroutine

! Evaluates at one point
subroutine llvm_call(this, outs, inps)
    class(LLVMDoubleVisitor), intent(inout) :: this
    real(c_double), dimension(:), intent(out) :: outs
    real(c_double), dimension(:), intent(in) :: inps

    if (.not. c_associated(this%ptr)) error stop "LLVMDoubleVisitor: not initialized"
    if (size(inps) /= this%nin .or. size(outs) /= this%nout) then
        error stop "LLVMDoubleVisitor: arrays of the wrong size"
    end if
    call c_llvm_double_visitor_call(this%ptr, outs, inps)
end subroutine

! Evaluates at size(inps, 2) points, stored one per column
subroutine llvm_call_batch(this, outs, inps)
    class(LLVMDoubleVisitor), intent(inout) :: this
    real(c_double), dimension(:, :), intent(out) :: outs
    real(c_double), dimension(:, :), intent(in) :: inps

    if (.not. c_associated(this%ptr)) error stop "LLVMDoubleVisitor: not initialized"
    if (size(inps, 1) /= this%nin .or. size(outs, 1) /= this%nout .or. &
        size(inps, 2) /= size(outs, 2)) then
        error stop "LLVMDoubleVisitor: arrays of the wrong shape"
    end if
    call c_llvm_double_visitor_call_batch(this%ptr, outs, inps, size(inps, 2, c_size_t))
end subroutine

! Returns the compiled function. It can be called concurrently from several
! threads, and is valid as long as the visitor is alive and not initialized
! again. As in C, its arguments are in the order (inps, outs).
subroutine llvm_get_function(this, fn)
    class(LLVMDoubleVisitor), intent(in) :: this
    procedure(llvm_double_function), pointer, intent(out) :: fn

    if (.not. c_associated(this%ptr)) error stop "LLVMDoubleVisitor: not initialized"
    call c_f_procpointer(c_llvm_double_visitor_get_function(this%ptr), fn)
end subroutine

subroutine llvm_free(this)
    class(LLVMDoubleVisitor), intent(inout) :: this

    if (c_associated(this%ptr)) call c_llvm_double_visitor_free(this%ptr)
    this%ptr = c_null_ptr
    this%nin = 0
    this%nout = 0
end subroutine

subroutine llvm_final(this)
    type(LLVMDoubleVisitor), intent(inout) :: this
    call this%free()
end subroutine

subroutine llvm_assign(a, b)
    class(LLVMDoubleVisitor), intent(inout) :: a
    class(LLVMDoubleVisitor), intent(in) :: b
    error stop "LLVMDoubleVisitor: cannot be copied, call init instead"
end subroutine

end module
