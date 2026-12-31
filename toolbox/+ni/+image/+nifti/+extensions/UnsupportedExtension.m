classdef UnsupportedExtension < ni.image.nifti.extensions.NiftiExtension
	properties (GetAccess = public, SetAccess = private)
		data(1,:)			uint8
	end
	
	properties (Access = private, Constant)
		extensionCodes = {
			0, "IGNORE"
			2, "DICOM"
			4, "AFNI"
			6, "COMMENT"
			8, "XCEDE"
			10, "JIMDIMINFO"
			12, "WORKDLOW_FWDS"
			14, "FREESURFER"
			16, "PYPICKLE"
			18, "MIND_IDENT"
			20, "B_VALUE"
			22, "SPHERICAL_DIRECTION"
			24, "DT_COMPONENT"
			26, "SHC_DEGREEORDER"
			28, "VOXBO"
			30, "CARET"
			32, "CIFTI"
			34, "VARIABLE_FRAME_TIMING"
			38, "EVAL"
			40, "MATLAB"
			42, "QUANTIPHYSE",
			44, "MRS"
			}
	end
	
	methods (Access = ?ni.image.nifti.extensions.NiftiExtension)
		function this = UnsupportedExtension
			this = this@ni.image.nifti.extensions.NiftiExtension(-1);
		end
	end
	
	methods (Access = protected)
		function this = onLoad (this, inputStream, esize)
			this.data = read(inputStream, 'uint8', esize);
			code = [this.extensionCodes{:,1}] == this.ecode;
			if any(code)
				this.code = this.extensionCodes{code,2};
			end
		end
		
		function buffer = onSave (this)
			buffer = this.data;
		end
	end
end
